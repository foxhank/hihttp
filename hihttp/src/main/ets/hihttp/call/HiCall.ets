import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiEventListener } from '../event/HiEventListener';

export interface HiCallback {
  onFailure(call: HiCall, error: Error): void;
  onResponse(call: HiCall, response: HiResponse): void;
}

export interface HiCallFactory {
  newCall(request: HiRequest): HiCall;
}

export interface HiCall {
  request(): HiRequest;
  execute(): Promise<HiResponse>;
  enqueue(callback: HiCallback): void;
  isExecuted(): boolean;
  isCanceled(): boolean;
  cancel(): void;
  timeout(): HiCallTimeout;
  clone(): HiCall;
  // 事件监听器（rcp 不暴露 DNS/连接级挂点，相应事件不会派发）
  eventListener(): HiEventListener;
}

// 超时容器：四个字段均为毫秒（builder 侧为秒，HiHttpClient 构造时换算），
// 字段名与单位必须一致，消费方不得再做二次换算
export class HiCallTimeout {
  readonly callTimeoutMillis: number;
  readonly readTimeoutMillis: number;
  readonly writeTimeoutMillis: number;
  readonly connectTimeoutMillis: number;

  constructor(
    callTimeoutMillis: number, readTimeoutMillis: number,
    writeTimeoutMillis: number, connectTimeoutMillis: number
  ) {
    this.callTimeoutMillis = callTimeoutMillis;
    this.readTimeoutMillis = readTimeoutMillis;
    this.writeTimeoutMillis = writeTimeoutMillis;
    this.connectTimeoutMillis = connectTimeoutMillis;
  }
}
