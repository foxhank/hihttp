import { HiDownloadExchange } from '../response/HiDownload';
import { HiUploadReader } from '../request/HiStreamingRequestBody';
import { HiCall, HiCallTimeout, HiCallback } from './HiCall';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiInterceptor } from '../interceptor/HiInterceptor';
import { HiRealInterceptorChain } from '../interceptor/HiRealInterceptorChain';
import { HiDispatcher } from './HiDispatcher';
import {
  HiEventListener,
  HiEventListenerAdapter,
  HiEventListenerFactory,
  HiCallEvent,
  HiCallStartEvent,
  HiCallEndEvent,
  HiCallFailedEvent
} from '../event/HiEventListener';
import { rcp } from '@kit.RemoteCommunicationKit';

export class HiRealCall implements HiCall {
  private readonly originalRequest: HiRequest;
  private readonly interceptors: HiInterceptor[];
  private readonly callTimeout: HiCallTimeout;
  private readonly dispatcher: HiDispatcher | undefined;
  private readonly session: rcp.Session | undefined;
  private readonly eventListenerFactory_: HiEventListenerFactory | undefined;
  private listener: HiEventListener | undefined = undefined;
  private activeDownload?: HiDownloadExchange;
  private activeUpload?: HiUploadReader;
  private activeRcpRequest: rcp.Request | undefined = undefined;
  private readonly networkStart: number;
  private executed: boolean = false;
  private canceled: boolean = false;

  constructor(originalRequest: HiRequest, interceptors: HiInterceptor[],
    callTimeout: HiCallTimeout, dispatcher?: HiDispatcher, session?: rcp.Session,
    eventListenerFactory?: HiEventListenerFactory, networkStart: number = interceptors.length) {
    this.networkStart = networkStart;
    this.originalRequest = originalRequest;
    this.interceptors = interceptors;
    this.callTimeout = callTimeout;
    this.dispatcher = dispatcher;
    this.session = session;
    this.eventListenerFactory_ = eventListenerFactory;
    this.listener = eventListenerFactory !== undefined ? eventListenerFactory.create(this) : new HiEventListenerAdapter();
  }

  request(): HiRequest {
    return this.originalRequest;
  }

  // 惰性创建：factory.create 需要已构造完成的 call 实例
  eventListener(): HiEventListener {
    if (this.listener === undefined) {
      if (this.eventListenerFactory_ !== undefined) {
        this.listener = this.eventListenerFactory_.create(this);
      } else {
        this.listener = new HiEventListenerAdapter();
      }
    }
    return this.listener;
  }

  async execute(): Promise<HiResponse> {
    if (this.executed) {
      throw new Error('Call already executed');
    }
    this.executed = true;
    if (this.dispatcher !== undefined) {
      this.dispatcher.executed(this);
    }
    const listener: HiEventListener = this.eventListener();
    listener.callStart(new HiCallStartEvent(this, Date.now()));
    try {
      const response: HiResponse = await this.getResponseWithInterceptorChain();
      listener.callEnd(new HiCallEndEvent(this, Date.now()));
      return response;
    } catch (e) {
      const err: Error = e instanceof Error ? e : new Error('Unknown error');
      listener.callFailed(new HiCallFailedEvent(this, Date.now(), err));
      throw err;
    } finally {
      if (this.dispatcher !== undefined) {
        this.dispatcher.finished(this);
      }
    }
  }

  enqueue(callback: HiCallback): void {
    this.enqueueOn(this.dispatcher, callback);
  }

  enqueueOn(dispatcher: HiDispatcher | undefined, callback: HiCallback): void {
    if (this.executed) {
      throw new Error('Call already executed');
    }
    this.executed = true;
    const listener: HiEventListener = this.eventListener();
    listener.callStart(new HiCallStartEvent(this, Date.now()));
    if (dispatcher !== undefined) {
      dispatcher.schedule(this, callback, (cb: HiCallback): void => this.runAsync(cb));
    } else {
      this.runAsync(callback);
    }
  }

  private runAsync(callback: HiCallback): void {
    const listener: HiEventListener = this.eventListener();
    this.getResponseWithInterceptorChain().then((response: HiResponse): void => {
      listener.callEnd(new HiCallEndEvent(this, Date.now()));
      callback.onResponse(this, response);
    }, (e: Error): void => {
      const err: Error = e instanceof Error ? e : new Error('Unknown error');
      listener.callFailed(new HiCallFailedEvent(this, Date.now(), err));
      callback.onFailure(this, err);
    });
  }

  isExecuted(): boolean {
    return this.executed;
  }

  isCanceled(): boolean {
    return this.canceled;
  }

  cancel(): void {
    if (this.canceled) { return; }
    this.canceled = true;
    // 真正掐断底层传输：rcp 会话级取消当前请求
    const req: rcp.Request | undefined = this.activeRcpRequest;
    if (this.session !== undefined && req !== undefined) {
      try {
        this.session.cancel(req);
      } catch (e) {
        // 取消失败不影响调用方
      }
    }
    try { this.activeUpload?.close(); } finally { this.activeDownload?.discard(); }
    this.eventListener().canceled?.(new HiCallEvent(this, Date.now()));
  }

  // 由 HiCallServerInterceptor 在 fetch 前后登记/清除底层 rcp 请求
  setActiveRcpRequest(rcpRequest: rcp.Request | undefined, upload?: HiUploadReader, download?: HiDownloadExchange): void {
    this.activeDownload = download;
    this.activeUpload = upload;
    this.activeRcpRequest = rcpRequest;
  }

  timeout(): HiCallTimeout {
    return this.callTimeout;
  }

  clone(): HiCall {
    return new HiRealCall(this.originalRequest, this.interceptors, this.callTimeout, this.dispatcher, this.session, this.eventListenerFactory_, this.networkStart);
  }

  private async getResponseWithInterceptorChain(): Promise<HiResponse> {
    const chain: HiRealInterceptorChain = new HiRealInterceptorChain(
      this.interceptors, 0, this.originalRequest, this,
      this.callTimeout.connectTimeoutMillis, this.callTimeout.readTimeoutMillis, this.callTimeout.writeTimeoutMillis,
      undefined, undefined, this.networkStart
    );
    if (this.canceled) { throw new Error('Canceled'); }
    const response: HiResponse = await this.runWithCallTimeout(chain.proceed(this.originalRequest));
    if (this.canceled) {
      response.close();
      throw new Error('Canceled');
    }
    return response;
  }

  // callTimeout 计时器：到时先 cancel（掐断 rcp 传输）再 reject。
  // 不用裸 Promise.race：此处对 work 始终 attach 了 then/catch，避免 unhandled rejection。
  private runWithCallTimeout(work: Promise<HiResponse>): Promise<HiResponse> {
    const ms: number = this.callTimeout.callTimeoutMillis;
    const that: HiRealCall = this;
    if (ms <= 0) {
      return work;
    }
    return new Promise<HiResponse>((resolve: (r: HiResponse) => void,
      reject: (e: Error) => void) => {
      const timer: number = setTimeout((): void => {
        that.cancel();
        reject(new Error('call timeout ' + ms + 'ms'));
      }, ms);
      work.then((r: HiResponse): void => {
        clearTimeout(timer);
        resolve(r);
      }).catch((e: Error): void => {
        clearTimeout(timer);
        reject(e instanceof Error ? e : new Error('Unknown error'));
      });
    });
  }
}
