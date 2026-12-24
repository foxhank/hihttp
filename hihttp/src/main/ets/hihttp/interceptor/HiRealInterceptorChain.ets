import { HiInterceptor } from './HiInterceptor';
import { HiChain } from './HiInterceptor';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCall } from '../call/HiCall';
import { HiEventListener, HiEventListenerAdapter } from '../event/HiEventListener';

// 内部实现类：不进入公共导出面，构造签名可自由演进
export class HiRealInterceptorChain implements HiChain {
  private readonly interceptors: HiInterceptor[];
  private readonly index: number;
  private readonly networkStart: number;
  private proceedCount: number = 0;
  private readonly request_: HiRequest;
  private readonly call_: HiCall | undefined;
  private readonly connectTimeout: number;
  private readonly readTimeout: number;
  private readonly writeTimeout: number;
  private readonly followSslRedirects_: boolean;
  private readonly followRedirects_: boolean;

  constructor(interceptors: HiInterceptor[], index: number, request: HiRequest, call?: HiCall,
    connectTimeout?: number, readTimeout?: number, writeTimeout?: number,
    followSslRedirects?: boolean, followRedirects?: boolean, networkStart: number = interceptors.length) {
    this.interceptors = interceptors;
    this.index = index;
    this.networkStart = networkStart;
    this.request_ = request;
    this.call_ = call;
    this.connectTimeout = connectTimeout === undefined ? 0 : connectTimeout;
    this.readTimeout = readTimeout === undefined ? 0 : readTimeout;
    this.writeTimeout = writeTimeout === undefined ? 0 : writeTimeout;
    this.followSslRedirects_ = followSslRedirects === undefined ? true : followSslRedirects;
    this.followRedirects_ = followRedirects === undefined ? true : followRedirects;
  }

  request(): HiRequest {
    return this.request_;
  }

  async proceed(request: HiRequest): Promise<HiResponse> {
    // 应用拦截器允许对同一 chain 多次 proceed（重定向/认证重试依赖此行为），
    // 这里只做越界防护，防止拦截器持有越界索引时取到 undefined
    if (this.index >= this.interceptors.length) {
      throw new Error('chain index out of bounds: ' + this.index + ' of ' + this.interceptors.length);
    }
    this.proceedCount++;
    if (this.index > this.networkStart) {
      if (request.url.host !== this.request_.url.host || request.url.effectivePort !== this.request_.url.effectivePort) {
        throw new Error('network interceptor must retain the same host and port');
      }
      if (this.proceedCount !== 1) {
        throw new Error('network interceptor must call proceed() exactly once');
      }
    }
    const next: HiRealInterceptorChain = new HiRealInterceptorChain(
      this.interceptors, this.index + 1, request, this.call_,
      this.connectTimeout, this.readTimeout, this.writeTimeout,
      this.followSslRedirects_, this.followRedirects_, this.networkStart
    );
    const interceptor: HiInterceptor = this.interceptors[this.index];
    const response: HiResponse = await interceptor.intercept(next);
    if (this.index >= this.networkStart && this.index + 1 < this.interceptors.length && next.proceedCount !== 1) {
      response.close();
      throw new Error('network interceptor must call proceed() exactly once');
    }
    return response;
  }

  call(): HiCall {
    if (this.call_ !== undefined) {
      return this.call_;
    }
    throw new Error('call not set');
  }

  eventListener(): HiEventListener {
    if (this.call_ !== undefined) {
      return this.call_.eventListener();
    }
    return new HiEventListenerAdapter();
  }

  connectTimeoutMillis(): number {
    return this.connectTimeout;
  }

  readTimeoutMillis(): number {
    return this.readTimeout;
  }

  writeTimeoutMillis(): number {
    return this.writeTimeout;
  }

  private checkTimeout(timeoutMillis: number): void {
    if (this.index > this.networkStart) {
      throw new Error("Timeouts can't be adjusted in a network interceptor");
    }
    if (!Number.isInteger(timeoutMillis) || timeoutMillis < 0 || timeoutMillis > 2147483647) {
      throw new Error('timeout out of range');
    }
  }

  // 超时覆盖只影响当前链及下游（毫秒），最终传导到 rcp 请求
  withConnectTimeout(timeoutMillis: number): HiChain {
    this.checkTimeout(timeoutMillis);
    return new HiRealInterceptorChain(
      this.interceptors, this.index, this.request_, this.call_,
      timeoutMillis, this.readTimeout, this.writeTimeout,
      this.followSslRedirects_, this.followRedirects_, this.networkStart
    );
  }

  withReadTimeout(timeoutMillis: number): HiChain {
    this.checkTimeout(timeoutMillis);
    return new HiRealInterceptorChain(
      this.interceptors, this.index, this.request_, this.call_,
      this.connectTimeout, timeoutMillis, this.writeTimeout,
      this.followSslRedirects_, this.followRedirects_, this.networkStart
    );
  }

  withWriteTimeout(timeoutMillis: number): HiChain {
    this.checkTimeout(timeoutMillis);
    return new HiRealInterceptorChain(
      this.interceptors, this.index, this.request_, this.call_,
      this.connectTimeout, this.readTimeout, timeoutMillis,
      this.followSslRedirects_, this.followRedirects_, this.networkStart
    );
  }

  followSslRedirects(): boolean {
    return this.followSslRedirects_;
  }

  followRedirects(): boolean {
    return this.followRedirects_;
  }
}
