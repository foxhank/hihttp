import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { describe, it, expect } from '@ohos/hypium';
import {
  HiEventListener,
  HiEventListenerAdapter,
  HiEventListenerFactory,
  HiCallStartEvent,
  HiCallEndEvent,
  HiCallFailedEvent,
  HiDispatcherQueueStartEvent,
  HiDispatcherQueueEndEvent,
  HiRequestHeadersStartEvent,
  HiRequestHeadersEndEvent,
  HiSatisfactionFailedEvent
} from '../../main/ets/hihttp/event/HiEventListener';
import { HiCall, HiCallback, HiCallTimeout } from '../../main/ets/hihttp/call/HiCall';
import { HiRealCall } from '../../main/ets/hihttp/call/HiRealCall';
import { HiDispatcher } from '../../main/ets/hihttp/call/HiDispatcher';
import { HiInterceptor } from '../../main/ets/hihttp/interceptor/HiInterceptor';
import { HiChain } from '../../main/ets/hihttp/interceptor/HiInterceptor';
import { HiCacheInterceptor } from '../../main/ets/hihttp/interceptor/HiCacheInterceptor';
import { HiRealInterceptorChain } from '../../main/ets/hihttp/interceptor/HiRealInterceptorChain';
import { HiCache } from '../../main/ets/hihttp/cache/HiCache';
import { HiCacheControlBuilder } from '../../main/ets/hihttp/cache/HiCacheControl';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

// 事件记录器：继承空实现，只覆写关心的回调
class RecordingListener extends HiEventListenerAdapter {
  readonly events: string[] = [];

  override callStart(event: HiCallStartEvent): void {
    this.events.push('callStart');
  }

  override callEnd(event: HiCallEndEvent): void {
    this.events.push('callEnd');
  }

  override callFailed(event: HiCallFailedEvent): void {
    this.events.push('callFailed');
  }

  override dispatcherQueueStart(event: HiDispatcherQueueStartEvent): void {
    this.events.push('dispatcherQueueStart');
  }

  override dispatcherQueueEnd(event: HiDispatcherQueueEndEvent): void {
    this.events.push('dispatcherQueueEnd');
  }

  override requestHeadersStart(event: HiRequestHeadersStartEvent): void {
    this.events.push('requestHeadersStart');
  }

  override requestHeadersEnd(event: HiRequestHeadersEndEvent): void {
    this.events.push('requestHeadersEnd');
  }

  override satisfactionFailed(event: HiSatisfactionFailedEvent): void {
    this.events.push('satisfactionFailed');
  }
}

class SharedFactory implements HiEventListenerFactory {
  private readonly listener: HiEventListener;

  constructor(listener: HiEventListener) {
    this.listener = listener;
  }

  create(call: HiCall): HiEventListener {
    return this.listener;
  }
}

class ScriptedInterceptor implements HiInterceptor {
  private readonly response: HiResponse;

  constructor(response: HiResponse) {
    this.response = response;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    return this.response;
  }
}

// 只触发 requestHeaders 事件的桩，替代真实网络层
class HeaderEventsInterceptor implements HiInterceptor {
  async intercept(chain: HiChain): Promise<HiResponse> {
    const listener: HiEventListener = chain.eventListener();
    listener.requestHeadersStart(new HiRequestHeadersStartEvent(chain.call(), Date.now()));
    listener.requestHeadersEnd(new HiRequestHeadersEndEvent(chain.call(), Date.now()));
    return chain.proceed(chain.request());
  }
}

function cannedResponse(request: HiRequest, code: number): HiResponse {
  return new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
    .request(request)
    .code(code)
    .headers(HiHeaders.of([]))
    .body(HiResponseBody.empty())
    .build();
}

class LatchCallback implements HiCallback {
  private readonly latch: EventLatch;
  private readonly name: string;

  constructor(latch: EventLatch, name: string) {
    this.latch = latch;
    this.name = name;
  }

  onFailure(call: HiCall, error: Error): void {
    this.latch.countDown(this.name + ':fail');
  }

  onResponse(call: HiCall, response: HiResponse): void {
    this.latch.countDown(this.name + ':ok');
  }
}

class EventLatch {
  readonly received: string[] = [];
  private readonly total: number;
  private count: number = 0;
  private resolveFn: ((v: void) => void) | undefined = undefined;

  constructor(total: number) {
    this.total = total;
  }

  promise(): Promise<void> {
    return new Promise<void>((resolve: (v: void) => void) => {
      this.resolveFn = resolve;
    });
  }

  callback(name: string): HiCallback {
    return new LatchCallback(this, name);
  }

  countDown(name: string): void {
    this.received.push(name);
    this.count++;
    if (this.count >= this.total && this.resolveFn !== undefined) {
      this.resolveFn();
    }
  }
}

export default function hiEventListenerWiringTest() {
  describe('EventListener wiring', () => {
    it('execute_emits_callStart_callEnd', 0, async () => {
      const listener: RecordingListener = new RecordingListener();
      const factory: SharedFactory = new SharedFactory(listener);
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://w.example.com/')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor(cannedResponse(initial, 200));
      const call: HiRealCall = new HiRealCall(initial, [scripted], new HiCallTimeout(0, 0, 0, 0), undefined, undefined, factory);
      await call.execute();
      expect(listener.events.length >= 2).assertTrue();
      expect(listener.events[0]).assertEqual('callStart');
      expect(listener.events[1]).assertEqual('callEnd');
      expect(listener.events.indexOf('callFailed')).assertEqual(-1);
    });

    it('execute_failure_emits_callStart_callFailed', 0, async () => {
      const listener: RecordingListener = new RecordingListener();
      const factory: SharedFactory = new SharedFactory(listener);
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://w.example.com/')).build();
      // 空拦截器链：chain 越界抛错，触发 callFailed
      const call: HiRealCall = new HiRealCall(initial, [], new HiCallTimeout(0, 0, 0, 0), undefined, undefined, factory);
      let threw: boolean = false;
      try {
        await call.execute();
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
      expect(listener.events[0]).assertEqual('callStart');
      expect(listener.events.indexOf('callFailed') !== -1).assertTrue();
      expect(listener.events.indexOf('callEnd')).assertEqual(-1);
    });

    it('enqueue_emits_call_events', 0, async () => {
      const listener: RecordingListener = new RecordingListener();
      const factory: SharedFactory = new SharedFactory(listener);
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://w.example.com/')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor(cannedResponse(initial, 200));
      const call: HiRealCall = new HiRealCall(initial, [scripted], new HiCallTimeout(0, 0, 0, 0), undefined, undefined, factory);
      const latch: EventLatch = new EventLatch(1);
      const done: Promise<void> = latch.promise();
      call.enqueue(latch.callback('c'));
      await done;
      expect(listener.events.indexOf('callStart')).assertEqual(0);
      expect(listener.events.indexOf('callEnd') !== -1).assertTrue();
    });

    it('dispatcher_queue_events_emitted', 0, async () => {
      const listener: RecordingListener = new RecordingListener();
      const factory: SharedFactory = new SharedFactory(listener);
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequests(1);
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://w.example.com/1')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor(cannedResponse(initial, 200));
      const first: HiRealCall = new HiRealCall(initial, [scripted], new HiCallTimeout(0, 0, 0, 0), d, undefined, factory);
      const secondReq: HiRequest = HiRequest.builder().url(HiUrl.parse('https://w2.example.com/')).build();
      const second: HiRealCall = new HiRealCall(secondReq, [scripted], new HiCallTimeout(0, 0, 0, 0), d, undefined, factory);
      const latch: EventLatch = new EventLatch(2);
      const done: Promise<void> = latch.promise();
      d.enqueue(first, latch.callback('first'));
      d.enqueue(second, latch.callback('second'));
      expect(d.queuedCallsCount()).assertEqual(1);
      await done;
      expect(listener.events.indexOf('dispatcherQueueStart') !== -1).assertTrue();
      expect(listener.events.indexOf('dispatcherQueueEnd') !== -1).assertTrue();
    });

    it('chain_eventListener_accessible_from_interceptor', 0, async () => {
      const listener: RecordingListener = new RecordingListener();
      const factory: SharedFactory = new SharedFactory(listener);
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://w.example.com/')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor(cannedResponse(initial, 200));
      const call: HiRealCall = new HiRealCall(initial, [new HeaderEventsInterceptor(), scripted],
        new HiCallTimeout(0, 0, 0, 0), undefined, undefined, factory);
      await call.execute();
      // HeaderEventsInterceptor 经 chain.eventListener() 派发的事件被收到
      expect(listener.events.indexOf('requestHeadersStart') !== -1).assertTrue();
      expect(listener.events.indexOf('requestHeadersEnd') !== -1).assertTrue();
    });

    it('onlyIfCached_miss_emits_satisfactionFailed', 0, async () => {
      const listener: RecordingListener = new RecordingListener();
      const factory: SharedFactory = new SharedFactory(listener);
      const cache: HiCache = new HiCache();
      const interceptor: HiCacheInterceptor = new HiCacheInterceptor(cache);
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://w.example.com/'))
        .cacheControl(new HiCacheControlBuilder().onlyIfCached(true).build())
        .build();
      const call: HiRealCall = new HiRealCall(initial, [], new HiCallTimeout(0, 0, 0, 0), undefined, undefined, factory);
      const chain: HiChain = new HiRealInterceptorChain([], 0, initial, call, 0, 0, 0);
      const final: HiResponse = await interceptor.intercept(chain);
      expect(final.code).assertEqual(504);
      expect(listener.events.indexOf('satisfactionFailed') !== -1).assertTrue();
    });
  });
}
