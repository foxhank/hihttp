import { HiTagKey, HiTagStore } from './HiTagKey';
import { HiUrl } from '../url/HiUrl';
import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiGzip } from '../compression/HiGzip';
import { HiRequestBody } from './HiRequestBody';
import { HiCacheControl } from '../cache/HiCacheControl';

export class HiRequest {
  readonly url: HiUrl;
  readonly method: string;
  readonly headers: HiHeaders;
  readonly body: HiRequestBody | undefined;
  private readonly typedTags: HiTagStore;
  readonly tags: Record<string, string>;
  readonly cacheUrlOverride: string;
  private lazyCacheControl: HiCacheControl | undefined = undefined;

  constructor(url: HiUrl, method: string, headers: HiHeaders, body: HiRequestBody | undefined, tags: Record<string, string>, cacheUrlOverride: string = '', typedTags: HiTagStore = new HiTagStore()) {
    this.typedTags = typedTags.copy();
    this.url = url;
    this.method = method;
    this.headers = headers;
    this.body = body;
    this.tags = tags;
    this.cacheUrlOverride = cacheUrlOverride;
  }

  static builder(): HiRequestBuilder {
    return new HiRequestBuilder();
  }

  newBuilder(): HiRequestBuilder {
    const builder: HiRequestBuilder = new HiRequestBuilder(this.typedTags);
    builder.url(this.url);
    builder.method(this.method, this.body);
    builder.headers(this.headers);
    const tagKeys: string[] = Object.keys(this.tags);
    for (let i: number = 0; i < tagKeys.length; i++) {
      builder.tag(tagKeys[i], this.tags[tagKeys[i]]);
    }
    builder.cacheUrlOverride(this.cacheUrlOverride);
    return builder;
  }

  tag<T>(key: HiTagKey<T>): T | undefined { return key.read(this.typedTags); }

  header(name: string): string | undefined {
    return this.headers.get(name);
  }

  headersForName(name: string): string[] {
    return this.headers.values(name);
  }

  isHttps(): boolean {
    return this.url.isHttps;
  }

  get cacheControl(): HiCacheControl {
    if (this.lazyCacheControl === undefined) {
      this.lazyCacheControl = HiCacheControl.parseHeaders(this.headers);
    }
    return this.lazyCacheControl;
  }

  toCurl(includeBody: boolean = true): string {
    let result: string = 'curl ' + shellEscape(this.url.toString());

    const contentType: string | undefined = this.body !== undefined ? this.body.contentType() : undefined;
    const defaultMethod: string = (includeBody && this.body !== undefined) ? 'POST' : 'GET';
    if (this.method !== defaultMethod) {
      result += ' \\\n  -X ' + shellEscape(this.method);
    }

    for (let i: number = 0; i < this.headers.size; i++) {
      const name: string = this.headers.name(i);
      const value: string = this.headers.value(i);
      if (contentType !== undefined && name.toLowerCase() === 'content-type') {
        continue;
      }
      result += ' \\\n  -H ' + shellEscape(name + ': ' + value);
    }

    if (contentType !== undefined) {
      result += ' \\\n  -H ' + shellEscape('Content-Type: ' + contentType);
    }

    if (includeBody && this.body !== undefined) {
      const bodyBytes: Uint8Array = this.body.bytes();
      if (bodyBytes.length > 0 && isPrintableAscii(bodyBytes)) {
        result += ' \\\n  --data ' + shellEscape(this.body.content);
      } else if (bodyBytes.length > 0) {
        // 二进制 body 无法安全内嵌到命令行，仅作近似表达
        result += ' \\\n  --data-binary @-';
        result += '\n# body: binary (' + bodyBytes.length + ' bytes)';
      }
    }

    return result;
  }

  toString(): string {
    return this.method + ' ' + this.url.toString();
  }
}

function shellEscape(s: string): string {
  // 全局替换：String.replace 传字符串只替换首个匹配，多个引号会漏转义
  return "'" + s.replace(/'/g, "'\\''") + "'";
}

function isPrintableAscii(bytes: Uint8Array): boolean {
  for (let i: number = 0; i < bytes.length; i++) {
    const b: number = bytes[i];
    if (b < 0x20 && b !== 0x09 && b !== 0x0A && b !== 0x0D) {
      return false;
    }
    if (b > 0x7E) {
      return false;
    }
  }
  return true;
}

class HiGzipRequestBody extends HiRequestBody {
  private readonly delegate: HiRequestBody;

  constructor(delegate: HiRequestBody) {
    super(delegate.mediaType, new Uint8Array(0), -1);
    this.delegate = delegate;
  }

  contentType(): string { return this.delegate.contentType(); }
  isOneShot(): boolean { return this.delegate.isOneShot(); }
  bytes(): Uint8Array { return this.writeTo(); }
  writeTo(): Uint8Array { return HiGzip.encode(this.delegate.writeTo()); }
}

export class HiRequestBuilder {
  private readonly typedTags: HiTagStore;

  constructor(baseTags?: HiTagStore) { this.typedTags = baseTags?.copy() ?? new HiTagStore(); }

  typedTag<T>(key: HiTagKey<T>, value: T | undefined): HiRequestBuilder {
    this.typedTags.set(key, value);
    return this;
  }

  private url_: HiUrl | undefined = undefined;
  private method_: string = 'GET';
  private p_headers: HiHeadersBuilder = new HiHeadersBuilder();
  private body_: HiRequestBody | undefined = undefined;
  private p_tags: Record<string, string> = {};
  private cacheUrlOverride_: string = '';

  url(u: HiUrl): HiRequestBuilder {
    this.url_ = u;
    return this;
  }

  urlString(u: string): HiRequestBuilder {
    const httpUrl: string = u.replace(/^ws:/i, 'http:').replace(/^wss:/i, 'https:');
    this.url_ = HiUrl.parse(httpUrl);
    return this;
  }

  method(m: string, body: HiRequestBody | undefined): HiRequestBuilder {
    if (m.length === 0) { throw new Error('method.isEmpty() == true'); }
    if (body === undefined && ['POST', 'PUT', 'PATCH', 'PROPPATCH', 'QUERY', 'REPORT'].indexOf(m) !== -1) {
      throw new Error('method ' + m + ' must have a request body.');
    }
    // 对齐 OkHttp：GET/HEAD 不允许携带请求体
    if ((m === 'GET' || m === 'HEAD') && body !== undefined) {
      throw new Error('method ' + m + ' must not have a request body');
    }
    this.method_ = m;
    this.body_ = body;
    return this;
  }

  get(): HiRequestBuilder {
    return this.method('GET', undefined);
  }

  head(): HiRequestBuilder {
    return this.method('HEAD', undefined);
  }

  post(body: HiRequestBody): HiRequestBuilder {
    return this.method('POST', body);
  }

  delete(body: HiRequestBody | undefined = HiRequestBody.createEmpty()): HiRequestBuilder {
    return this.method('DELETE', body);
  }

  query(body: HiRequestBody): HiRequestBuilder {
    return this.method('QUERY', body);
  }

  put(body: HiRequestBody): HiRequestBuilder {
    return this.method('PUT', body);
  }

  patch(body: HiRequestBody): HiRequestBuilder {
    return this.method('PATCH', body);
  }

  addHeader(name: string, value: string): HiRequestBuilder {
    this.p_headers.add(name, value);
    return this;
  }

  header(name: string, value: string): HiRequestBuilder {
    this.p_headers.set(name, value);
    return this;
  }

  removeHeader(name: string): HiRequestBuilder {
    this.p_headers.removeAll(name);
    return this;
  }

  headers(h: HiHeaders): HiRequestBuilder {
    this.p_headers = h.newBuilder();
    return this;
  }

  cacheControl(cacheControl: HiCacheControl): HiRequestBuilder {
    const value: string = cacheControl.toString();
    if (value.length === 0) {
      return this.removeHeader('Cache-Control');
    }
    return this.header('Cache-Control', value);
  }

  tag(key: string, value: string): HiRequestBuilder {
    this.p_tags[key] = value;
    return this;
  }

  cacheUrlOverride(url: string): HiRequestBuilder {
    this.cacheUrlOverride_ = url;
    return this;
  }

  gzip(): HiRequestBuilder {
    if (this.body_ === undefined) { throw new Error('cannot gzip a request that has no body'); }
    if (this.p_headers.get('Content-Encoding') !== undefined) { throw new Error('Content-Encoding already set'); }
    this.p_headers.add('Content-Encoding', 'gzip');
    this.body_ = new HiGzipRequestBody(this.body_);
    return this;
  }

  build(): HiRequest {
    if (this.url_ === undefined) {
      throw new Error('url is required');
    }
    const builtHeaders: HiHeaders = this.p_headers.build();
    const tags: Record<string, string> = {};
    for (const key of Object.keys(this.p_tags)) { tags[key] = this.p_tags[key]; }
    return new HiRequest(this.url_, this.method_, builtHeaders, this.body_, tags, this.cacheUrlOverride_, this.typedTags);
  }
}
