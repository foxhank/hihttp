import { HiInterceptor } from './HiInterceptor';
import { HiChain } from './HiInterceptor';
import { HiRequest } from '../request/HiRequest';
import { HiRequestBuilder } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiUrl } from '../url/HiUrl';
import { HiAuthenticator } from '../auth/HiAuthenticator';
import { HiRoute } from '../auth/HiRoute';

export class HiRetryAndFollowUpInterceptor implements HiInterceptor {
  private readonly maxFollowUps: number = 20;
  private readonly followRedirects: boolean;
  private readonly followSslRedirects: boolean;
  private readonly authenticator: HiAuthenticator | undefined;

  private readonly retryOnConnectionFailure: boolean;

  private readonly httpProxy: string;
  constructor(followRedirects: boolean, followSslRedirects: boolean, authenticator?: HiAuthenticator,
    retryOnConnectionFailure: boolean = true, httpProxy: string = '') {
    this.httpProxy = httpProxy;
    this.retryOnConnectionFailure = retryOnConnectionFailure;
    this.followRedirects = followRedirects;
    this.followSslRedirects = followSslRedirects;
    this.authenticator = authenticator;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    let request: HiRequest = chain.request();
    let response: HiResponse = await chain.proceed(request);
    let followUpCount: number = 0;

    while (true) {
      if (chain.call().isCanceled()) {
        throw new Error('Canceled');
      }

      const next: HiRequest | undefined = this.followUp(request, response);
      if (next === undefined) { return response; }
      if (next.body !== undefined && next.body.isOneShot()) { return response; }
      response.close();
      followUpCount++;
      if (followUpCount > this.maxFollowUps) {
        throw new Error('Too many follow-up requests: ' + followUpCount);
      }

      request = next;
      response = HiRetryAndFollowUpInterceptor.withPrior(await chain.proceed(request), response);
    }
  }

  private followUp(request: HiRequest, response: HiResponse): HiRequest | undefined {
    if (response.code === 407) {
      // RCP 没有在此链提供已验证的 HTTP 代理路由；绝不调用源站认证器处理代理挑战。
      if (this.httpProxy.length > 0) { return undefined; }
      response.close();
      throw new Error('Received HTTP_PROXY_AUTH (407) without a verified HTTP proxy route');
    }
    if (response.code === 401) {
      if (this.authenticator === undefined) { return undefined; }
      const route: HiRoute = new HiRoute(request.url, this.httpProxy, request.url.isHttps ? 'https' : 'http');
      return this.authenticator.authenticate(route, response);
    }
    if (response.code === 408 || response.code === 503) {
      if (response.priorResponse?.code === response.code ||
        (response.code === 408 && !this.retryOnConnectionFailure)) { return undefined; }
      const retryAfter: string | undefined = response.header('Retry-After');
      const retryNow: boolean = retryAfter === undefined ? response.code === 408 : /^0+$/.test(retryAfter);
      return retryNow ? request : undefined;
    }
    if (!this.followRedirects || !response.isRedirect()) {
      return undefined;
    }

    const location: string | undefined = response.header('Location');
    if (location === undefined) {
      return undefined;
    }

    const newUrl: HiUrl | undefined = request.url.resolve(location);
    if (newUrl === undefined) {
      return undefined;
    }

    // followSslRedirects 控制任意 scheme 变化（http<->https），OkHttp 同语义
    if (request.url.isHttps !== newUrl.isHttps && !this.followSslRedirects) {
      return undefined;
    }

    const builder: HiRequestBuilder = request.newBuilder().url(newUrl);

    // 跨源（scheme/host/port 任一变化）不携带原凭据，对齐 OkHttp sameConnection 语义
    const sameOrigin: boolean = newUrl.host.toLowerCase() === request.url.host.toLowerCase()
      && newUrl.effectivePort === request.url.effectivePort
      && newUrl.isHttps === request.url.isHttps;
    if (!sameOrigin) {
      builder.removeHeader('Authorization');
    }

    const methodChange: boolean = response.code !== 307 && response.code !== 308 &&
      request.method !== 'GET' && request.method !== 'HEAD' && request.method !== 'PROPFIND';
    if (methodChange) {
      builder.get();
      builder.removeHeader('Content-Length');
      builder.removeHeader('Content-Type');
      builder.removeHeader('Transfer-Encoding');
    }

    return builder.build();
  }

  private static withPrior(response: HiResponse, prior: HiResponse): HiResponse {
    return response.newBuilder().priorResponse(prior).build();
  }

}
