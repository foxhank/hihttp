import { combineCacheHeaders } from './HiCacheHeaders';
import { fileIo as fs } from '@kit.CoreFileKit';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiResponseBuilder } from '../response/HiResponse';
import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiMediaType } from '../headers/HiMediaType';
import { HiResponseBody } from '../response/HiResponseBody';
import { HiCacheKey } from './HiCacheKey';
import { HiProtocolHelper } from '../protocol/HiProtocol';
import { HiCacheStore } from './HiCacheStore';
import { HiCacheValidator } from './HiCacheValidator';
import { HiCacheStrategy } from './HiCacheStrategy';

const JOURNAL_FILE: string = 'journal';
const ENTRY_HEADER: string = 'entry_header';
const ENTRY_BODY: string = 'entry_body';
const VERSION: number = 3;

// 行格式：key \t size \t lastAccessSeq
class HiJournalLine {
  readonly key: string;
  readonly size: number;
  readonly lastAccessSeq: number;

  constructor(key: string, size: number, lastAccessSeq: number) {
    this.key = key;
    this.size = size;
    this.lastAccessSeq = lastAccessSeq;
  }
}

export class HiDiskCache implements HiCacheStore {
  private readonly directory: string;
  private p_maxSize: number;
  private currentSize: number = 0;
  private isClosed_: boolean = false;
  private writeSuccessCount_: number = 0;
  private writeAbortCount_: number = 0;
  private networkCount_: number = 0;
  private hitCount_: number = 0;
  private requestCount_: number = 0;
  private readonly keys: string[] = [];
  private readonly sizes: number[] = [];
  private readonly accessSeqs: number[] = [];
  private accessCounter: number = 0;

  constructor(directory: string, maxSize: number) {
    if (!Number.isSafeInteger(maxSize) || maxSize <= 0 || directory.trim() === '') {
      throw new Error('A cache directory and a positive maximum size are required');
    }
    this.directory = directory;
    this.p_maxSize = maxSize;
  }

  get directoryPath(): string { return this.directory; }

  initialize(): Promise<void> { return this.serialized<void>(() => this.ready()); }

  // A snapshot, not a JVM mutable iterator. Reading metadata does not touch LRU order.
  urls(): Promise<string[]> {
    return this.serialized<string[]>(async (): Promise<string[]> => {
      await this.ready();
      const result: string[] = [];
      for (const key of this.keys) {
        try {
          const raw: string = await fs.readText(this.entryDir(key) + '/' + ENTRY_HEADER);
          result.push(HiDiskCache.deserializeEntry(raw).request.url.toString());
        } catch { /* Skip incomplete entries as on a cache miss. */ }
      }
      return result;
    });
  }

  // 惰性初始化：首次操作时自动加载目录与 journal，调用方无需显式初始化
  private readyPromise: Promise<void> | undefined = undefined;

  // 操作互斥：多个并发请求可能同时操作同一缓存实例，put/get/remove 的
  // 多步异步序列交错会破坏 size 统计与 journal 一致性，故串行化执行
  private opQueue: Promise<void> = Promise.resolve();

  private serialized<T>(operation: () => Promise<T>): Promise<T> {
    const run: Promise<T> = this.opQueue.then(operation);
    this.opQueue = run.then((_v: T): void => {
    }, (_e: Error): void => {
    });
    return run;
  }

  private ready(): Promise<void> {
    if (this.readyPromise === undefined) {
      this.readyPromise = this.doInit();
    }
    return this.readyPromise;
  }

  private async doInit(): Promise<void> {
    await this.ensureDirectory();
    await this.loadJournal();
  }

  async put(key: string, request: HiRequest, response: HiResponse): Promise<HiResponse> {
    return this.serialized<HiResponse>(() => this.doPut(key, request, response));
  }

  private async doPut(key: string, request: HiRequest, response: HiResponse): Promise<HiResponse> {
    if (this.isClosed_) {
      return response;
    }
    await this.ready();
    if (!HiCacheValidator.isCacheable(response, request)) {
      return response;
    }

    const entryDir: string = this.entryDir(key);
    try {
      await this.ensureDir(entryDir);

      // 提交标记模式：先删 header，再写 body，最后写 header。
      // 任意时刻中断，header 缺失即视为未写入，get 按未命中处理并自愈，
      // 避免崩溃后"旧 header + 半截 body"被当作完整条目返回
      const headerPath: string = entryDir + '/' + ENTRY_HEADER;
      try {
        if (await fs.access(headerPath)) {
          await fs.unlink(headerPath);
        }
      } catch (_e) {
      }

      const bodyBytes: Uint8Array = response.body.peekBytes();
      const bodyPath: string = entryDir + '/' + ENTRY_BODY;
      const bodyFile: fs.File = await fs.open(bodyPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try { await fs.write(bodyFile.fd, bodyBytes.slice().buffer); } finally { await fs.close(bodyFile); }

      const headerJson: string = HiDiskCache.serializeEntry(request, response);
      const file: fs.File = await fs.open(headerPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try { await fs.write(file.fd, headerJson); } finally { await fs.close(file); }

      const entrySize: number = headerJson.length + bodyBytes.length;

      const idx: number = this.keys.indexOf(key);
      if (idx !== -1) {
        this.currentSize -= this.sizes[idx];
        this.sizes[idx] = entrySize;
        this.accessSeqs[idx] = ++this.accessCounter;
      } else {
        this.keys.push(key);
        this.sizes.push(entrySize);
        this.accessSeqs.push(++this.accessCounter);
      }
      this.currentSize += entrySize;

      while (this.currentSize > this.p_maxSize && this.keys.length > 0) {
        await this.evictOne();
      }

      this.writeSuccessCount_++;
      await this.saveJournal();
      return response;
    } catch (e) {
      this.writeAbortCount_++;
      try {
        await this.removeEntryDir(key);
      } catch (_e) {
      }
      return response;
    }
  }

  async get(key: string): Promise<HiResponse | undefined> {
    return this.serialized<HiResponse | undefined>(() => this.doGet(key));
  }

  private async doGet(key: string): Promise<HiResponse | undefined> {
    if (this.isClosed_) {
      return undefined;
    }
    await this.ready();
    const headerPath: string = this.entryDir(key) + '/' + ENTRY_HEADER;
    if (!(await fs.access(headerPath))) {
      // journal 记录的条目在磁盘上已丢失（进程中断等）：自愈剔除，避免
      // 幽灵条目虚增 size 统计并挤占真实条目的配额
      const idx: number = this.keys.indexOf(key);
      if (idx !== -1) {
        this.currentSize -= this.sizes[idx];
        this.keys.splice(idx, 1);
        this.sizes.splice(idx, 1);
        this.accessSeqs.splice(idx, 1);
        try {
          await this.saveJournal();
        } catch (_e) {
        }
      }
      return undefined;
    }
    try {
      const headerJson: string = await fs.readText(headerPath);
      const entry: HiDiskCacheEntry = HiDiskCache.deserializeEntry(headerJson);

      const bodyPath: string = this.entryDir(key) + '/' + ENTRY_BODY;
      let bodyData: Uint8Array = new Uint8Array(0);
      if (await fs.access(bodyPath)) {
        const stat: fs.Stat = await fs.stat(bodyPath);
        if (stat.size > 0) {
          const buf: ArrayBuffer = new ArrayBuffer(stat.size);
          const bodyFile: fs.File = await fs.open(bodyPath, fs.OpenMode.READ_ONLY);
          const readBytes: number = await fs.read(bodyFile.fd, buf);
          await fs.close(bodyFile);
          bodyData = new Uint8Array(buf, 0, readBytes);
        }
      }

      const idx: number = this.keys.indexOf(key);
      if (idx !== -1) {
        this.accessSeqs[idx] = ++this.accessCounter;
      }

      return this.buildResponse(entry, bodyData);
    } catch (e) {
      return undefined;
    }
  }

  private buildResponse(entry: HiDiskCacheEntry, bodyData: Uint8Array): HiResponse {
    const mediaType: HiMediaType | undefined = entry.mediaType.length > 0 ? HiMediaType.get(entry.mediaType) : undefined;
    const body: HiResponseBody = new HiResponseBody(mediaType, bodyData, true);
    return new HiResponseBuilder()
      .protocol(HiProtocolHelper.get(entry.protocol))
      .request(entry.request)
      .code(entry.code)
      .message(entry.message)
      .headers(entry.headers)
      .body(body)
      .sentRequestAtMillis(entry.sentRequestAtMillis)
      .receivedResponseAtMillis(entry.receivedResponseAtMillis)
      .build();
  }

  async remove(key: string): Promise<void> {
    return this.serialized<void>(() => this.doRemove(key));
  }

  private async doRemove(key: string): Promise<void> {
    await this.ready();
    const idx: number = this.keys.indexOf(key);
    if (idx !== -1) {
      this.currentSize -= this.sizes[idx];
      this.keys.splice(idx, 1);
      this.sizes.splice(idx, 1);
      this.accessSeqs.splice(idx, 1);
    }
    await this.removeEntryDir(key);
    await this.saveJournal();
  }

  async update(key: string, networkResponse: HiResponse, cachedResponse: HiResponse): Promise<HiResponse> {
    return this.serialized<HiResponse>(() => this.doUpdate(key, networkResponse, cachedResponse));
  }

  private async doUpdate(key: string, networkResponse: HiResponse, cachedResponse: HiResponse): Promise<HiResponse> {
    const merged: HiResponse = cachedResponse.newBuilder()
      .headers(combineCacheHeaders(cachedResponse.headers, networkResponse.headers))
      .sentRequestAtMillis(networkResponse.sentRequestAtMillis)
      .receivedResponseAtMillis(networkResponse.receivedResponseAtMillis)
      .build();

    // 存原始请求而非 networkResponse.request——后者是携带 If-None-Match 的条件请求。
    // 注意此处必须直调 doRemove/doPut：公开包装带互斥，互斥区内再入队会死锁
    const request: HiRequest = cachedResponse.request;
    await this.doRemove(key);
    if (HiCacheValidator.isCacheable(merged, request)) {
      await this.doPut(key, request, merged);
    }
    return merged;
  }

  size(): number {
    return this.currentSize;
  }

  entryCount(): number {
    return this.keys.length;
  }

  maxSize(): number {
    return this.p_maxSize;
  }

  requestCount(): number {
    return this.requestCount_;
  }

  networkCount(): number {
    return this.networkCount_;
  }

  hitCount(): number {
    return this.hitCount_;
  }

  writeSuccessCount(): number {
    return this.writeSuccessCount_;
  }

  writeAbortCount(): number {
    return this.writeAbortCount_;
  }

  trackResponse(strategy: HiCacheStrategy): void {
    this.requestCount_++;
    if (strategy.networkRequest !== undefined) {
      this.networkCount_++;
    } else if (strategy.cacheResponse !== undefined) {
      this.hitCount_++;
    }
  }

  trackConditionalCacheHit(): void {
    this.hitCount_++;
  }

  isClosed(): boolean {
    return this.isClosed_;
  }

  close(): void {
    this.isClosed_ = true;
  }

  async evictAll(): Promise<void> {
    return this.serialized<void>(() => this.doEvictAll());
  }

  private async doEvictAll(): Promise<void> {
    await this.ready();
    for (let i: number = 0; i < this.keys.length; i++) {
      await this.removeEntryDir(this.keys[i]);
    }
    this.keys.length = 0;
    this.sizes.length = 0;
    this.accessSeqs.length = 0;
    this.currentSize = 0;
    await this.saveJournal();
  }

  clear(): Promise<void> {
    return this.evictAll();
  }

  async flush(): Promise<void> {
    return this.serialized<void>(async (): Promise<void> => { await this.ready(); await this.saveJournal(); });
  }

  async delete(): Promise<void> {
    return this.serialized<void>(async (): Promise<void> => {
      await this.doEvictAll();
      try {
        if (await fs.access(this.directory)) {
          await fs.rmdir(this.directory);
        }
      } catch (_e) {
      }
    });
  }

  // LRU：淘汰访问序号最小的条目（get/put 命中会刷新序号）
  private async evictOne(): Promise<void> {
    if (this.keys.length === 0) {
      return;
    }
    let oldestIdx: number = 0;
    for (let i: number = 1; i < this.keys.length; i++) {
      if (this.accessSeqs[i] < this.accessSeqs[oldestIdx]) {
        oldestIdx = i;
      }
    }
    await this.doRemove(this.keys[oldestIdx]);
  }

  private entryDir(key: string): string {
    if (!HiDiskCache.safeKey(key)) { throw new Error('Invalid disk cache key'); }
    return this.directory + '/' + key;
  }

  private static safeKey(key: string): boolean {
    return key.length > 0 && key.length <= 120 && !/[^a-z0-9_-]/.test(key) && key !== JOURNAL_FILE;
  }

  private async ensureDirectory(): Promise<void> {
    if (!(await fs.access(this.directory))) {
      await fs.mkdir(this.directory, true);
    }
  }

  private async ensureDir(path: string): Promise<void> {
    if (!(await fs.access(path))) {
      await fs.mkdir(path, true);
    }
  }

  private async removeEntryDir(key: string): Promise<void> {
    const dir: string = this.entryDir(key);
    if (!(await fs.access(dir))) {
      return;
    }
    const headerPath: string = dir + '/' + ENTRY_HEADER;
    const bodyPath: string = dir + '/' + ENTRY_BODY;
    try {
      if (await fs.access(headerPath)) {
        await fs.unlink(headerPath);
      }
    } catch (_e) {
    }
    try {
      if (await fs.access(bodyPath)) {
        await fs.unlink(bodyPath);
      }
    } catch (_e) {
    }
    try {
      await fs.rmdir(dir);
    } catch (_e) {
    }
  }

  private async loadJournal(): Promise<void> {
    const journalPath: string = this.directory + '/' + JOURNAL_FILE;
    if (!(await fs.access(journalPath))) {
      return;
    }
    try {
      const content: string = await fs.readText(journalPath);
      const lines: string[] = content.split('\n');
      for (let i: number = 0; i < lines.length; i++) {
        const line: string = lines[i].trim();
        if (line.length === 0) {
          continue;
        }
        const line1: HiJournalLine | undefined = HiDiskCache.parseJournalLine(line);
        if (line1 !== undefined && this.keys.indexOf(line1.key) === -1) {
          this.keys.push(line1.key);
          this.sizes.push(line1.size);
          this.accessSeqs.push(line1.lastAccessSeq);
          this.currentSize += line1.size;
          if (line1.lastAccessSeq > this.accessCounter) {
            this.accessCounter = line1.lastAccessSeq;
          }
        }
      }
    } catch (_e) {
    }
  }

  private static parseJournalLine(line: string): HiJournalLine | undefined {
    const parts: string[] = line.split('\t');
    if (parts.length < 2) {
      return undefined;
    }
    const key: string = parts[0];
    const size: number = Number(parts[1]);
    if (!HiDiskCache.safeKey(key) || !Number.isSafeInteger(size) || size < 0) {
      return undefined;
    }
    let seq: number = 0;
    if (parts.length >= 3) {
      const parsed: number = parseInt(parts[2], 10);
      if (Number.isSafeInteger(parsed) && parsed >= 0) {
        seq = parsed;
      }
    }
    return new HiJournalLine(key, size, seq);
  }

  private async saveJournal(): Promise<void> {
    const journalPath: string = this.directory + '/' + JOURNAL_FILE;
    try {
      const lines: string[] = [];
      for (let i: number = 0; i < this.keys.length; i++) {
        lines.push(this.keys[i] + '\t' + this.sizes[i] + '\t' + this.accessSeqs[i]);
      }
      const content: string = lines.join('\n');
      const file: fs.File = await fs.open(journalPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try { await fs.write(file.fd, content); } finally { await fs.close(file); }
    } catch (_e) {
    }
  }

  private static serializeEntry(request: HiRequest, response: HiResponse): string {
    const headerNames: string[] = [];
    const headerValues: string[] = [];
    for (let i: number = 0; i < response.headers.size; i++) {
      headerNames.push(response.headers.name(i));
      headerValues.push(response.headers.value(i));
    }
    const mediaTypeObj: HiMediaType | undefined = response.body.mediaType;
    const mediaType: string = mediaTypeObj !== undefined ? mediaTypeObj.toString() : '';
    const fields: string[] = HiCacheKey.varyFields(response);
    const varyHeaders: string[] = [];
    for (let i: number = 0; i < request.headers.size; i++) {
      const name: string = request.headers.name(i);
      if (fields.indexOf(name.toLowerCase()) >= 0) {
        varyHeaders.push(name, request.headers.value(i));
      }
    }
    const obj: HiDiskCacheSerializedEntry = {
      protocol: response.protocol,
      varyHeaders: varyHeaders,
      url: request.url.toString(),
      method: request.method,
      code: response.code,
      message: response.message,
      headerNames: headerNames,
      headerValues: headerValues,
      mediaType: mediaType,
      sentRequestAtMillis: response.sentRequestAtMillis,
      receivedResponseAtMillis: response.receivedResponseAtMillis,
      version: VERSION
    };
    return JSON.stringify(obj);
  }

  private static deserializeEntry(json: string): HiDiskCacheEntry {
    const obj: HiDiskCacheSerializedEntry = JSON.parse(json) as HiDiskCacheSerializedEntry;
    if (obj.version !== VERSION || !Array.isArray(obj.varyHeaders)) {
      throw new Error('Unsupported cache metadata');
    }
    const request: HiRequest = HiRequest.builder().urlString(obj.url).headers(HiHeaders.of(obj.varyHeaders))
      .method(obj.method, undefined).build();
    const headerNames: string[] = obj.headerNames;
    const headerValues: string[] = obj.headerValues;
    const builder: HiHeadersBuilder = new HiHeadersBuilder();
    for (let i: number = 0; i < headerNames.length; i++) {
      builder.add(headerNames[i], headerValues[i]);
    }
    const headers: HiHeaders = builder.build();

    return new HiDiskCacheEntry(obj.protocol, request, obj.code, obj.message, headers, obj.mediaType, obj.sentRequestAtMillis, obj.receivedResponseAtMillis);
  }

}

class HiDiskCacheEntry {
  readonly protocol: string;
  readonly request: HiRequest;
  readonly code: number;
  readonly message: string;
  readonly headers: HiHeaders;
  readonly mediaType: string;
  readonly sentRequestAtMillis: number;
  readonly receivedResponseAtMillis: number;

  constructor(protocol: string, request: HiRequest, code: number, message: string, headers: HiHeaders,
    mediaType: string, sentRequestAtMillis: number, receivedResponseAtMillis: number) {
    this.protocol = protocol;
    this.request = request;
    this.code = code;
    this.message = message;
    this.headers = headers;
    this.mediaType = mediaType;
    this.sentRequestAtMillis = sentRequestAtMillis;
    this.receivedResponseAtMillis = receivedResponseAtMillis;
  }
}

interface HiDiskCacheSerializedEntry {
  protocol: string;
  varyHeaders: string[];
  url: string;
  method: string;
  code: number;
  message: string;
  headerNames: string[];
  headerValues: string[];
  mediaType: string;
  sentRequestAtMillis: number;
  receivedResponseAtMillis: number;
  version: number;
}
