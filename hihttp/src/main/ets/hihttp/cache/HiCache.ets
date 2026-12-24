import { combineCacheHeaders } from './HiCacheHeaders';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCacheStore } from './HiCacheStore';
import { HiCacheValidator } from './HiCacheValidator';
import { HiCacheControl } from './HiCacheControl';
import { HiCacheStrategy } from './HiCacheStrategy';

export class HiCache implements HiCacheStore {
  private readonly storeKeys: string[] = [];
  private readonly storeEntries: HiCacheEntry[] = [];
  private p_maxSize: number;
  private currentSize: number = 0;
  private writeSuccessCount_: number = 0;
  private writeAbortCount_: number = 0;
  private networkCount_: number = 0;
  private hitCount_: number = 0;
  private requestCount_: number = 0;
  private isClosed_: boolean = false;
  // 单调递增访问序号：替代毫秒时间戳，避免同毫秒内 put/get 产生 LRU 平局
  private accessCounter: number = 0;

  constructor(maxSize: number = 10 * 1024 * 1024) {
    this.p_maxSize = maxSize;
  }

  async put(key: string, request: HiRequest, response: HiResponse): Promise<HiResponse> {
    if (this.isClosed_) {
      return response;
    }
    if (!HiCacheValidator.isCacheable(response, request)) {
      return response;
    }

    const entry: HiCacheEntry = new HiCacheEntry(request, HiCache.snapshot(response), Date.now());
    entry.lastAccessSeq = ++this.accessCounter;
    const responseSize: number = HiCache.estimateSize(response);

    if (responseSize > this.p_maxSize) {
      return response;
    }

    while (this.currentSize + responseSize > this.p_maxSize && this.storeKeys.length > 0) {
      this.evictOne();
    }

    const idx: number = this.storeKeys.indexOf(key);
    if (idx !== -1) {
      // 覆盖时先扣除旧条目体积，避免统计虚增
      this.currentSize -= HiCache.estimateSize(this.storeEntries[idx].response);
      this.storeEntries[idx] = entry;
    } else {
      this.storeKeys.push(key);
      this.storeEntries.push(entry);
    }
    this.currentSize += responseSize;
    this.writeSuccessCount_++;

    return response;
  }

  async get(key: string): Promise<HiResponse | undefined> {
    const idx: number = this.storeKeys.indexOf(key);
    if (idx === -1) {
      return undefined;
    }
    const entry: HiCacheEntry = this.storeEntries[idx];
    entry.lastAccessSeq = ++this.accessCounter;
    return HiCache.snapshot(entry.response);
  }

  async remove(key: string): Promise<void> {
    const idx: number = this.storeKeys.indexOf(key);
    if (idx === -1) {
      return;
    }
    this.currentSize -= HiCache.estimateSize(this.storeEntries[idx].response);
    this.storeKeys.splice(idx, 1);
    this.storeEntries.splice(idx, 1);
  }

  // 304 协商返回：合并响应头并写回存储（对齐 OkHttp Cache.update 语义）
  async update(key: string, networkResponse: HiResponse, cachedResponse: HiResponse): Promise<HiResponse> {
    const merged: HiResponse = cachedResponse.newBuilder()
      .headers(combineCacheHeaders(cachedResponse.headers, networkResponse.headers))
      .sentRequestAtMillis(networkResponse.sentRequestAtMillis)
      .receivedResponseAtMillis(networkResponse.receivedResponseAtMillis)
      .build();
    const idx: number = this.storeKeys.indexOf(key);
    if (idx !== -1) {
      this.currentSize -= HiCache.estimateSize(this.storeEntries[idx].response);
      const entry: HiCacheEntry = new HiCacheEntry(merged.request, HiCache.snapshot(merged), Date.now());
      this.storeEntries[idx] = entry;
      this.currentSize += HiCache.estimateSize(merged);
    }
    return merged;
  }

  // 字节数（对齐 OkHttp Cache.size 语义）
  size(): number {
    return this.currentSize;
  }

  entryCount(): number {
    return this.storeKeys.length;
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

  // 对齐 OkHttp：close 仅停止读写、保留数据（flush 语义），显式清空用 clear()
  close(): void {
    this.isClosed_ = true;
  }

  async clear(): Promise<void> {
    this.storeKeys.length = 0;
    this.storeEntries.length = 0;
    this.currentSize = 0;
  }

  evictAll(): Promise<void> {
    return this.clear();
  }

  // LRU：淘汰访问序号最小的条目（get 命中会刷新序号）
  private evictOne(): void {
    if (this.storeEntries.length === 0) {
      return;
    }
    let oldestIdx: number = 0;
    for (let i: number = 1; i < this.storeEntries.length; i++) {
      if (this.storeEntries[i].lastAccessSeq < this.storeEntries[oldestIdx].lastAccessSeq) {
        oldestIdx = i;
      }
    }
    this.remove(this.storeKeys[oldestIdx]);
  }

  private static snapshot(response: HiResponse): HiResponse {
    return response.newBuilder().body(response.peekBody(response.body.contentLength())).build();
  }

  private static estimateSize(response: HiResponse): number {
    return response.body.contentLength() + response.headers.size * 64;
  }

}

export class HiCacheEntry {
  readonly request: HiRequest;
  readonly response: HiResponse;
  readonly createdAt: number;
  lastAccessSeq: number = 0;

  constructor(request: HiRequest, response: HiResponse, createdAt: number) {
    this.request = request;
    this.response = response;
    this.createdAt = createdAt;
  }
}
