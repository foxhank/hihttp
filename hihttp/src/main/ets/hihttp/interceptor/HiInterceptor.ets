import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCall } from '../call/HiCall';
import { HiEventListener } from '../event/HiEventListener';

export interface HiChain {
  request(): HiRequest;
  proceed(request: HiRequest): Promise<HiResponse>;
  call(): HiCall;
  eventListener(): HiEventListener;
  // 超时均为毫秒，withX 覆盖值会传导到 rcp 请求的 connectMs/transferMs
  connectTimeoutMillis(): number;
  readTimeoutMillis(): number;
  writeTimeoutMillis(): number;
  withConnectTimeout(timeoutMillis: number): HiChain;
  withReadTimeout(timeoutMillis: number): HiChain;
  withWriteTimeout(timeoutMillis: number): HiChain;
  followSslRedirects(): boolean;
  followRedirects(): boolean;
}

export interface HiInterceptor {
  intercept(chain: HiChain): Promise<HiResponse>;
}
