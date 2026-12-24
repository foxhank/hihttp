import { HiExternalBody } from '../response/HiDownload';
import { HiInterceptor } from './HiInterceptor';
import { HiChain } from './HiInterceptor';
import { HiRequest } from '../request/HiRequest';
import { HiRequestBuilder } from '../request/HiRequest';
import { HiRequestBody } from '../request/HiRequestBody';
import { HiResponse } from '../response/HiResponse';
import { HiResponseBody } from '../response/HiResponseBody';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiCookieJar } from '../cookie/HiCookieJar';
import { HiCookieParser } from '../cookie/HiCookieParser';
import { HiGzip } from '../compression/HiGzip';
import { HiUrl } from '../url/HiUrl';
import { HiCookie } from '../cookie/HiCookie';

export class HiBridgeInterceptor implements HiInterceptor {
  private readonly cookieJar: HiCookieJar | undefined;

  constructor(cookieJar: HiCookieJar | undefined) {
    this.cookieJar = cookieJar;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    let userRequest: HiRequest = chain.request();
    const requestBuilder: HiRequestBuilder = userRequest.newBuilder();

    const body: HiRequestBody | undefined = userRequest.body;
    if (body !== undefined) {
      const contentType: string = body.contentType();
      if (contentType.length > 0) {
        requestBuilder.header('Content-Type', contentType);
      }
      if (body.contentLength >= 0) {
        requestBuilder.header('Content-Length', body.contentLength.toString()).removeHeader('Transfer-Encoding');
      } else {
        requestBuilder.header('Transfer-Encoding', 'chunked').removeHeader('Content-Length');
      }
    }

    if (userRequest.header('Host') === undefined) {
      requestBuilder.header('Host', HiBridgeInterceptor.hostHeader(userRequest.url, false));
    }

    if (userRequest.header('Connection') === undefined) {
      requestBuilder.header('Connection', 'Keep-Alive');
    }

    const transparentGzip: boolean = userRequest.header('Accept-Encoding') === undefined && userRequest.header('Range') === undefined;
    if (transparentGzip) {
      requestBuilder.header('Accept-Encoding', 'gzip');
    }

    if (userRequest.header('User-Agent') === undefined) {
      requestBuilder.header('User-Agent', 'okhttp/5.3.2');
    }

    if (this.cookieJar !== undefined) {
      const cookies: HiCookie[] = this.cookieJar.loadForRequest(userRequest.url);
      if (cookies.length > 0) {
        const cookieHeader: string = HiBridgeInterceptor.cookieHeader(cookies);
        requestBuilder.header('Cookie', cookieHeader);
      }
    }

    const networkRequest: HiRequest = requestBuilder.build();
    let networkResponse: HiResponse = await chain.proceed(networkRequest);
    if (transparentGzip && !(networkResponse.body instanceof HiExternalBody) && userRequest.method !== 'HEAD') {
      networkResponse = HiBridgeInterceptor.decompress(networkResponse);
    }

    if (this.cookieJar !== undefined) {
      const cookies: HiCookie[] = HiCookieParser.parseSetCookieHeaders(
        networkResponse.headers.values('Set-Cookie'), networkRequest.url
      );
      if (cookies.length > 0) {
        this.cookieJar.saveFromResponse(networkRequest.url, cookies);
      }
    }

    return networkResponse.newBuilder().request(userRequest).build();
  }

  // 响应侧 gzip 解压（对齐 OkHttp BridgeInterceptor）：
  // - 无 Content-Encoding：rcp 已透明解压并剥离头，直接透传
  // - 有头且 body 含 gzip magic：本层解压并剥离编码头
  // - 有头但 body 非 gzip：rcp 已解压但头未剥离，仅剥离陈旧头
  // - 解压失败：原样返回（保留 Content-Encoding），不交付静默损坏的数据
  private static decompress(response: HiResponse): HiResponse {
    const encoding: string | undefined = response.header('Content-Encoding');
    if (encoding === undefined) {
      return response;
    }
    if (encoding.toLowerCase() !== 'gzip') {
      // br/deflate 等由 rcp 协商处理，本层不碰
      return response;
    }
    const body: Uint8Array = response.body.peekBytes();
    if (body.length > 0 && HiGzip.isGzip(body)) {
      let decoded: Uint8Array;
      try {
        decoded = HiGzip.decode(body);
      } catch (e) {
        return response;
      }
      return response.newBuilder()
        .removeHeader('Content-Encoding')
        .removeHeader('Content-Length')
        .body(new HiResponseBody(response.body.mediaType, decoded, true))
        .build();
    }
    // body 非 gzip：头是陈旧信息，剥离以免上层误解
    return response.newBuilder()
      .removeHeader('Content-Encoding')
      .removeHeader('Content-Length')
      .build();
  }

  private static hostHeader(url: HiUrl, includeDefaultPort: boolean): string {
    if (url.host.length === 0) {
      return '';
    }
    const host: string = url.host.includes(':') ? '[' + url.host + ']' : url.host;
    if (includeDefaultPort || url.port !== (url.isHttps ? 443 : 80)) {
      return host + ':' + url.effectivePort;
    }
    return host;
  }

  private static cookieHeader(cookies: HiCookie[]): string {
    const parts: string[] = [];
    for (let i: number = 0; i < cookies.length; i++) {
      parts.push(cookies[i].name + '=' + cookies[i].value);
    }
    return parts.join('; ');
  }
}
