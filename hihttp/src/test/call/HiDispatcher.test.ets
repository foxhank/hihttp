import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { describe, it, expect } from '@ohos/hypium';
import { HiDispatcher } from '../../main/ets/hihttp/call/HiDispatcher';
import { HiCallback, HiCall } from '../../main/ets/hihttp/call/HiCall';
import { HiCallTimeout } from '../../main/ets/hihttp/call/HiCall';
import { HiRealCall } from '../../main/ets/hihttp/call/HiRealCall';
import { HiInterceptor } from '../../main/ets/hihttp/interceptor/HiInterceptor';
import { HiChain } from '../../main/ets/hihttp/interceptor/HiInterceptor';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

class StubInterceptor implements HiInterceptor {
  observedRunningCount: number = -1;
  private dispatcherProbe: HiDispatcher | undefined = undefined;

  constructor(dispatcherProbe?: HiDispatcher) {
    this.dispatcherProbe = dispatcherProbe;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    if (this.dispatcherProbe !== undefined) {
      this.observedRunningCount = this.dispatcherProbe.runningCallsCount();
    }
    return new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
      .request(chain.request())
      .code(200)
      .headers(HiHeaders.of([]))
      .body(HiResponseBody.empty())
      .build();
  }
}

function makeCall(url: string, dispatcher?: HiDispatcher): HiRealCall {
  const req: HiRequest = HiRequest.builder().url(HiUrl.parse(url)).build();
  return new HiRealCall(req, [new StubInterceptor()], new HiCallTimeout(0, 0, 0, 0), dispatcher);
}

// 计数门闩：收集 N 个事件后 resolve，避免异步回调时序抖动
class LatchCallback implements HiCallback {
  private readonly latch: CallbackLatch;

  constructor(latch: CallbackLatch) {
    this.latch = latch;
  }

  onFailure(call: HiCall, error: Error): void {
    this.latch.received.push('fail:' + error.message);
    this.latch.countDownInternal();
  }

  onResponse(call: HiCall, response: HiResponse): void {
    this.latch.received.push('ok:' + response.code);
    this.latch.countDownInternal();
  }
}

class CallbackLatch {
  readonly received: string[] = [];
  private readonly total: number;
  private count: number = 0;
  private resolveFn: ((v: void) => void) | undefined = undefined;

  constructor(total: number) {
    this.total = total;
  }

  callback(): HiCallback {
    return new LatchCallback(this);
  }

  promise(): Promise<void> {
    return new Promise<void>((resolve: (v: void) => void) => {
      this.resolveFn = resolve;
    });
  }

  countDownInternal(): void {
    this.count++;
    if (this.count >= this.total && this.resolveFn !== undefined) {
      this.resolveFn();
    }
  }
}

export default function hiDispatcherTest() {
  describe('HiDispatcher', () => {
    it('maxRequests_default', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      expect(d.getMaxRequests()).assertEqual(64);
    });
    it('maxRequestsPerHost_default', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      expect(d.getMaxRequestsPerHost()).assertEqual(5);
    });
    it('setMaxRequests', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequests(10);
      expect(d.getMaxRequests()).assertEqual(10);
    });
    it('setMaxRequestsPerHost', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequestsPerHost(3);
      expect(d.getMaxRequestsPerHost()).assertEqual(3);
    });
    it('setMaxRequests_throwsIfZero', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      let threw: boolean = false;
      try { d.setMaxRequests(0); } catch (e) { threw = true; }
      expect(threw).assertTrue();
    });
    it('setMaxRequests_throwsIfNegative', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      let threw: boolean = false;
      try { d.setMaxRequests(-1); } catch (e) { threw = true; }
      expect(threw).assertTrue();
    });
    it('setMaxRequestsPerHost_throwsIfZero', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      let threw: boolean = false;
      try { d.setMaxRequestsPerHost(0); } catch (e) { threw = true; }
      expect(threw).assertTrue();
    });
    it('runningCallsCount_initial', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      expect(d.runningCallsCount()).assertEqual(0);
    });
    it('queuedCallsCount_initial', 0, () => {
      const d: HiDispatcher = new HiDispatcher();
      expect(d.queuedCallsCount()).assertEqual(0);
    });
  });

  describe('HiDispatcher enqueue behaviors', () => {
    it('queued_call_delivers_user_callback', 0, async () => {
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequests(1);
      const latch: CallbackLatch = new CallbackLatch(2);
      d.enqueue(makeCall('https://a.example.com/'), latch.callback());
      d.enqueue(makeCall('https://b.example.com/'), latch.callback());
      expect(d.queuedCallsCount()).assertEqual(1);
      await latch.promise();
      expect(latch.received.length).assertEqual(2);
      expect(latch.received[0]).assertEqual('ok:200');
      expect(latch.received[1]).assertEqual('ok:200');
      expect(d.queuedCallsCount()).assertEqual(0);
      expect(d.runningCallsCount()).assertEqual(0);
    });

    it('perHostLimit_queues_same_host_only', 0, async () => {
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequestsPerHost(1);
      const latch: CallbackLatch = new CallbackLatch(3);
      d.enqueue(makeCall('https://same.example.com/1'), latch.callback());
      d.enqueue(makeCall('https://same.example.com/2'), latch.callback());
      d.enqueue(makeCall('https://other.example.com/'), latch.callback());
      // 同 host 第二个排队，跨 host 不受影响
      expect(d.queuedCallsCount()).assertEqual(1);
      expect(d.runningCallsCount()).assertEqual(2);
      await latch.promise();
      expect(latch.received.length).assertEqual(3);
    });

    it('promote_skips_saturated_host', 0, async () => {
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequests(2);
      d.setMaxRequestsPerHost(1);
      const latch: CallbackLatch = new CallbackLatch(3);
      // hostA 占满运行位，hostB 排队；hostA 完成后 hostB 被提升
      d.enqueue(makeCall('https://a.example.com/'), latch.callback());
      d.enqueue(makeCall('https://b.example.com/'), latch.callback());
      d.enqueue(makeCall('https://a.example.com/2'), latch.callback());
      expect(d.queuedCallsCount()).assertEqual(1);
      await latch.promise();
      expect(d.runningCallsCount()).assertEqual(0);
    });

    it('execute_tracked_by_dispatcher', 0, async () => {
      const d: HiDispatcher = new HiDispatcher();
      const req: HiRequest = HiRequest.builder().url(HiUrl.parse('https://c.example.com/')).build();
      const probe: StubInterceptor = new StubInterceptor(d);
      const call: HiRealCall = new HiRealCall(req, [probe], new HiCallTimeout(0, 0, 0, 0), d);
      await call.execute();
      // 拦截器执行期间 dispatcher 已计入运行数，结束后释放
      expect(probe.observedRunningCount).assertEqual(1);
      expect(d.runningCallsCount()).assertEqual(0);
    });

    it('shutdown_rejects_new_enqueue', 0, async () => {
      const d: HiDispatcher = new HiDispatcher();
      d.shutdown();
      const latch: CallbackLatch = new CallbackLatch(1);
      const done: Promise<void> = latch.promise();
      d.enqueue(makeCall('https://d.example.com/'), latch.callback());
      await done;
      expect(latch.received[0]).assertEqual('fail:dispatcher is shut down');
    });

    it('shutdownNow_fails_queued_and_cancels_running', 0, async () => {
      const d: HiDispatcher = new HiDispatcher();
      d.setMaxRequests(1);
      const first: HiRealCall = makeCall('https://e.example.com/');
      const queuedLatch: CallbackLatch = new CallbackLatch(1);
      const done: Promise<void> = queuedLatch.promise();
      d.enqueue(first, queuedLatch.callback());
      const second: HiRealCall = makeCall('https://f.example.com/');
      d.enqueue(second, queuedLatch.callback());
      expect(d.queuedCallsCount()).assertEqual(1);
      d.shutdownNow();
      expect(d.queuedCallsCount()).assertEqual(0);
      expect(first.isCanceled()).assertTrue();
      await done;
      expect(queuedLatch.received[0]).assertEqual('fail:dispatcher is shut down');
    });
  });
}
