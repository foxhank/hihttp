import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiRequest } from '../request/HiRequest';
import { HiResponseBody } from './HiResponseBody';
import { HiCacheControl } from '../cache/HiCacheControl';
import { HiChallenge } from '../auth/HiChallenge';
import { HiProtocol } from '../protocol/HiProtocol';
import { HiProtocolHelper } from '../protocol/HiProtocol';
import { HiHandshake } from '../ssl/HiHandshake';
import { HiTrailersSource } from './HiTrailersSource';

export class HiResponse {
  readonly protocol: HiProtocol;
  readonly code: number;
  readonly message: string;
  readonly request: HiRequest;
  readonly headers: HiHeaders;
  readonly body: HiResponseBody;
  readonly handshake: HiHandshake | undefined;
  readonly sentRequestAtMillis: number;
  readonly receivedResponseAtMillis: number;
  readonly networkResponse: HiResponse | undefined;
  readonly cacheResponse: HiResponse | undefined;
  readonly priorResponse: HiResponse | undefined;
  private lazyTrailers: HiTrailersSource | undefined = undefined;

  private lazyCacheControl: HiCacheControl | undefined = undefined;

  constructor(
    protocol: HiProtocol, code: number, message: string, request: HiRequest,
    headers: HiHeaders, body: HiResponseBody, handshake: HiHandshake | undefined,
    sentRequestAtMillis: number, receivedResponseAtMillis: number,
    networkResponse?: HiResponse, cacheResponse?: HiResponse, priorResponse?: HiResponse
  ) {
    this.protocol = protocol;
    this.code = code;
    this.message = message;
    this.request = request;
    this.headers = headers;
    this.body = body;
    this.handshake = handshake;
    this.sentRequestAtMillis = sentRequestAtMillis;
    this.receivedResponseAtMillis = receivedResponseAtMillis;
    this.networkResponse = networkResponse;
    this.cacheResponse = cacheResponse;
    this.priorResponse = priorResponse;
  }

  isSuccessful(): boolean {
    return this.code >= 200 && this.code < 300;
  }

  isRedirect(): boolean {
    return this.code === 300 || this.code === 301 || this.code === 302 ||
      this.code === 303 || this.code === 307 || this.code === 308;
  }

  header(name: string): string | undefined;
  header(name: string, defaultValue: string): string;
  header(name: string, defaultValue?: string): string | undefined {
    const result: string | undefined = this.headers.get(name);
    if (result !== undefined) {
      return result;
    }
    return defaultValue;
  }

  headersForName(name: string): string[] {
    return this.headers.values(name);
  }

  get cacheControl(): HiCacheControl {
    if (this.lazyCacheControl === undefined) {
      this.lazyCacheControl = HiCacheControl.parseHeaders(this.headers);
    }
    return this.lazyCacheControl;
  }

  challenges(): HiChallenge[] {
    const headerName: string = this.code === 401 ? 'WWW-Authenticate' : this.code === 407 ? 'Proxy-Authenticate' : '';
    if (headerName.length === 0) { return []; }
    const values: string[] = this.headers.values(headerName);
    const result: HiChallenge[] = [];
    for (let i: number = 0; i < values.length; i++) {
      HiResponse.readChallenges(values[i], result);
    }
    return result;
  }

  private static readChallenges(header: string, result: HiChallenge[]): void {
    // Token names exclude delimiters; quoted parameter values may contain commas and escaped quotes.
    const token: RegExp = /[^\t ,="]+/y;
    const param: RegExp = /([^\t ,="]+)[ \t]*=[ \t]*(?:"((?:[^"\\]|\\.)*)"|([^\t ,="]+))/y;
    const token68: RegExp = /([a-zA-Z0-9._~+/-]+=*)[ \t]*(?=,|$)/y;
    let pos: number = 0;
    while (pos < header.length) {
      while (pos < header.length && /[ \t,]/.test(header[pos])) { pos++; }
      token.lastIndex = pos;
      const scheme: RegExpExecArray | null = token.exec(header);
      if (scheme === null) { return; }
      pos = token.lastIndex;
      while (pos < header.length && /[ \t]/.test(header[pos])) { pos++; }
      const params: Map<string, string> = new Map<string, string>();
      token68.lastIndex = pos;
      const opaque: RegExpExecArray | null = token68.exec(header);
      if (opaque !== null) {
        result.push(new HiChallenge(scheme[0], '', params, opaque[1]));
        pos = token68.lastIndex;
        continue;
      }
      while (pos < header.length) {
        while (pos < header.length && /[ \t,]/.test(header[pos])) { pos++; }
        param.lastIndex = pos;
        const pair: RegExpExecArray | null = param.exec(header);
        if (pair === null) {
          token.lastIndex = pos;
          const next: RegExpExecArray | null = token.exec(header);
          if (next !== null && /^\s*=/.test(header.substring(token.lastIndex))) { return; }
          break;
        }
        const key: string = pair[1].toLowerCase();
        if (params.has(key)) { return; }
        params.set(key, pair[2] === undefined ? pair[3] : pair[2].replace(/\\(.)/g, '$1'));
        pos = param.lastIndex;
        while (pos < header.length && /[ \t]/.test(header[pos])) { pos++; }
        if (pos < header.length && header[pos] !== ',') { return; }
      }
      result.push(new HiChallenge(scheme[0], params.get('realm') ?? '', params));
    }
  }

  close(): void {
    this.body.close();
  }

  trailers(): HiHeaders {
    if (this.lazyTrailers !== undefined) {
      return this.lazyTrailers.get();
    }
    return HiHeaders.of([]);
  }

  peekTrailers(): HiHeaders | undefined {
    if (this.lazyTrailers !== undefined) {
      return this.lazyTrailers.peek();
    }
    return HiTrailersSource.EMPTY.peek();
  }

  setTrailers(trailers: HiTrailersSource): void {
    this.lazyTrailers = trailers;
  }

  peekBody(byteCount: number): HiResponseBody {
    return HiResponseBody.createFromBytes(this.body.mediaType, this.body.peekBytes(byteCount));
  }

  newBuilder(): HiResponseBuilder {
    return new HiResponseBuilder()
      .protocol(this.protocol)
      .code(this.code)
      .message(this.message)
      .request(this.request)
      .headers(this.headers)
      .body(this.body)
      .handshake(this.handshake)
      .sentRequestAtMillis(this.sentRequestAtMillis)
      .receivedResponseAtMillis(this.receivedResponseAtMillis)
      .networkResponse(this.networkResponse)
      .cacheResponse(this.cacheResponse)
      .priorResponse(this.priorResponse)
      .trailers(this.lazyTrailers ?? HiTrailersSource.EMPTY);
  }

  toString(): string {
    return HiProtocolHelper.display(this.protocol) + ' ' + this.code + ' ' + this.message;
  }
}

export class HiResponseBuilder {
  private p_protocol: HiProtocol | undefined = undefined;
  private p_code: number = -1;
  private p_message: string | undefined = undefined;
  private p_request: HiRequest | undefined = undefined;
  private p_headers: HiHeadersBuilder = new HiHeadersBuilder();
  private p_body: HiResponseBody = HiResponseBody.empty();
  private p_handshake: HiHandshake | undefined = undefined;
  private p_sentRequestAtMillis: number = 0;
  private p_receivedResponseAtMillis: number = 0;
  private p_networkResponse: HiResponse | undefined = undefined;
  private p_cacheResponse: HiResponse | undefined = undefined;
  private p_priorResponse: HiResponse | undefined = undefined;

  protocol(p: HiProtocol): HiResponseBuilder { this.p_protocol = p; return this; }
  code(c: number): HiResponseBuilder { this.p_code = c; return this; }
  message(m: string): HiResponseBuilder { this.p_message = m; return this; }
  request(r: HiRequest): HiResponseBuilder { this.p_request = r; return this; }
  headers(h: HiHeaders): HiResponseBuilder { this.p_headers = h.newBuilder(); return this; }
  body(b: HiResponseBody): HiResponseBuilder { this.p_body = b; return this; }
  handshake(h: HiHandshake | undefined): HiResponseBuilder { this.p_handshake = h; return this; }
  sentRequestAtMillis(t: number): HiResponseBuilder { this.p_sentRequestAtMillis = t; return this; }
  receivedResponseAtMillis(t: number): HiResponseBuilder { this.p_receivedResponseAtMillis = t; return this; }
  networkResponse(r: HiResponse | undefined): HiResponseBuilder { this.checkSupportResponse(r); this.p_networkResponse = r; return this; }
  cacheResponse(r: HiResponse | undefined): HiResponseBuilder { this.checkSupportResponse(r); this.p_cacheResponse = r; return this; }
  private checkSupportResponse(r: HiResponse | undefined): void {
    if (r !== undefined && (r.priorResponse !== undefined || r.cacheResponse !== undefined || r.networkResponse !== undefined)) {
      throw new Error('nested support response');
    }
  }
  priorResponse(r: HiResponse | undefined): HiResponseBuilder { this.p_priorResponse = r; return this; }

  header(name: string, value: string): HiResponseBuilder {
    this.p_headers.set(name, value);
    return this;
  }

  addHeader(name: string, value: string): HiResponseBuilder {
    this.p_headers.add(name, value);
    return this;
  }

  removeHeader(name: string): HiResponseBuilder {
    this.p_headers.removeAll(name);
    return this;
  }

  trailers(trailersSource: HiTrailersSource): HiResponseBuilder {
    this.p_trailers = trailersSource;
    return this;
  }

  private p_trailers: HiTrailersSource | undefined = undefined;

  build(): HiResponse {
    if (this.p_code < 0) { throw new Error('code < 0: ' + this.p_code); }
    if (this.p_request === undefined) {
      throw new Error('request is required');
    }
    if (this.p_protocol === undefined) { throw new Error('protocol == null'); }
    if (this.p_message === undefined) { throw new Error('message == null'); }
    const response: HiResponse = new HiResponse(
      this.p_protocol, this.p_code, this.p_message, this.p_request,
      this.p_headers.build(), this.p_body, this.p_handshake,
      this.p_sentRequestAtMillis, this.p_receivedResponseAtMillis,
      this.p_networkResponse, this.p_cacheResponse, this.p_priorResponse
    );
    if (this.p_trailers !== undefined) {
      response.setTrailers(this.p_trailers);
    }
    return response;
  }
}
