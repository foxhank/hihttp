import { HiCall, HiCallback } from './HiCall';

import { HiRealCall } from './HiRealCall';
import { HiResponse } from '../response/HiResponse';
import {
  HiDispatcherQueueStartEvent,
  HiDispatcherQueueEndEvent
} from '../event/HiEventListener';

// 排队项：call 与用户 callback 绑定存储，保证 promote 时回调不丢失
class HiQueuedCall {
  readonly call: HiCall;
  readonly callback: HiCallback;

  readonly start: (callback: HiCallback) => void;

  constructor(call: HiCall, callback: HiCallback, start: (callback: HiCallback) => void) {
    this.call = call;
    this.callback = callback;
    this.start = start;
  }
}

export class HiDispatcher {
  private p_maxRequests: number = 64;
  private p_maxRequestsPerHost: number = 5;
  private syncCalls: HiCall[] = [];
  private asyncCalls: HiCall[] = [];
  private readyCalls: HiQueuedCall[] = [];
  private hostCounts: Map<string, number> = new Map<string, number>();
  private shutDown: boolean = false;

  idleCallback: (() => void) | undefined = undefined;

  getMaxRequests(): number { return this.p_maxRequests; }
  setMaxRequests(max: number): void {
    if (!Number.isInteger(max) || max < 1 || max > 2147483647) { throw new Error('max < 1: ' + max); }
    this.p_maxRequests = max;
    this.promoteCalls();
  }

  getMaxRequestsPerHost(): number { return this.p_maxRequestsPerHost; }
  setMaxRequestsPerHost(max: number): void {
    if (!Number.isInteger(max) || max < 1 || max > 2147483647) { throw new Error('max < 1: ' + max); }
    this.p_maxRequestsPerHost = max;
    this.promoteCalls();
  }

  enqueue(call: HiCall, callback: HiCallback): void {
    if (call instanceof HiRealCall) {
      call.enqueueOn(this, callback);
    } else {
      this.schedule(call, callback, (cb: HiCallback): void => call.enqueue(cb));
    }
  }

  schedule(call: HiCall, callback: HiCallback, start: (callback: HiCallback) => void): void {
    if (this.shutDown) {
      callback.onFailure(call, new Error('dispatcher is shut down'));
      return;
    }
    if (this.asyncCalls.length < this.p_maxRequests
      && this.hostCountOf(call) < this.p_maxRequestsPerHost) {
      this.markRunning(call);
      start(new HiDispatcherCallback(this, call, callback));
    } else {
      call.eventListener().dispatcherQueueStart(new HiDispatcherQueueStartEvent(call, Date.now()));
      this.readyCalls.push(new HiQueuedCall(call, callback, start));
    }
  }

  // 同步 execute() 纳入运行统计；finished 由调用方在 finally 中触发
  executed(call: HiCall): void {
    this.syncCalls.push(call);
  }

  finished(call: HiCall): void {
    const idx: number = this.asyncCalls.indexOf(call);
    if (idx !== -1) {
      this.asyncCalls.splice(idx, 1);
      this.releaseHost(call);
    } else {
      const syncIndex: number = this.syncCalls.indexOf(call);
      if (syncIndex === -1) { return; }
      this.syncCalls.splice(syncIndex, 1);
    }
    this.promoteCalls();
    if (this.runningCallsCount() === 0 && this.readyCalls.length === 0
      && this.idleCallback !== undefined) {
      this.idleCallback();
    }
  }

  runningCallsCount(): number {
    return this.syncCalls.length + this.asyncCalls.length;
  }

  runningCalls(): HiCall[] {
    return this.syncCalls.concat(this.asyncCalls);
  }

  queuedCalls(): HiCall[] {
    return this.readyCalls.map((entry: HiQueuedCall): HiCall => entry.call);
  }

  cancelAll(): void {
    const calls: HiCall[] = this.queuedCalls().concat(this.runningCalls());
    for (const call of calls) { call.cancel(); }
  }

  queuedCallsCount(): number {
    return this.readyCalls.length;
  }

  shutdown(): void {
    this.shutDown = true;
    const rejected: HiQueuedCall[] = this.readyCalls;
    this.readyCalls = [];
    for (const item of rejected) {
      item.call.eventListener().dispatcherQueueEnd(new HiDispatcherQueueEndEvent(item.call, Date.now()));
      item.callback.onFailure(item.call, new Error('executor rejected'));
    }
  }

  shutdownNow(): void {
    this.shutDown = true;
    const queued: HiQueuedCall[] = this.readyCalls;
    this.readyCalls = [];
    for (let i: number = 0; i < queued.length; i++) {
      queued[i].callback.onFailure(queued[i].call, new Error('dispatcher is shut down'));
    }
    const running: HiCall[] = this.runningCalls();
    for (let j: number = 0; j < running.length; j++) {
      running[j].cancel();
    }
  }

  private markRunning(call: HiCall): void {
    this.asyncCalls.push(call);
    const host: string = call.request().url.host.toLowerCase();
    const current: number | undefined = this.hostCounts.get(host);
    this.hostCounts.set(host, (current === undefined ? 0 : current) + 1);
  }

  private releaseHost(call: HiCall): void {
    const host: string = call.request().url.host.toLowerCase();
    const current: number | undefined = this.hostCounts.get(host);
    if (current === undefined) {
      return;
    }
    if (current <= 1) {
      this.hostCounts.delete(host);
    } else {
      this.hostCounts.set(host, current - 1);
    }
  }

  private hostCountOf(call: HiCall): number {
    const host: string = call.request().url.host.toLowerCase();
    const current: number | undefined = this.hostCounts.get(host);
    return current === undefined ? 0 : current;
  }

  // 循环提升：跳过 host 配额已满的队头项，避免单一 host 打满时饿死其他 host
  private promoteCalls(): void {
    while (this.asyncCalls.length < this.p_maxRequests && this.readyCalls.length > 0) {
      let pick: number = -1;
      for (let i: number = 0; i < this.readyCalls.length; i++) {
        if (this.hostCountOf(this.readyCalls[i].call) < this.p_maxRequestsPerHost) {
          pick = i;
          break;
        }
      }
      if (pick === -1) {
        return;
      }
      const entry: HiQueuedCall = this.readyCalls.splice(pick, 1)[0];
      entry.call.eventListener().dispatcherQueueEnd(new HiDispatcherQueueEndEvent(entry.call, Date.now()));
      this.markRunning(entry.call);
      entry.start(new HiDispatcherCallback(this, entry.call, entry.callback));
    }
  }
}

class HiDispatcherCallback implements HiCallback {
  private dispatcher: HiDispatcher;
  private call: HiCall;
  private userCallback: HiCallback;

  constructor(dispatcher: HiDispatcher, call: HiCall, userCallback: HiCallback) {
    this.dispatcher = dispatcher;
    this.call = call;
    this.userCallback = userCallback;
  }

  onFailure(call: HiCall, error: Error): void {
    try {
      this.userCallback.onFailure(call, error);
    } finally {
      this.dispatcher.finished(this.call);
    }
  }

  onResponse(call: HiCall, response: HiResponse): void {
    try {
      this.userCallback.onResponse(call, response);
    } finally {
      this.dispatcher.finished(this.call);
    }
  }
}
