import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { describe, it, expect } from '@ohos/hypium';
import {
  HiEventListenerAdapter,
  HiNoOpEventListenerFactory,
  HiCallStartEvent,
  HiCallEndEvent,
  HiCallFailedEvent,
  HiDnsStartEvent,
  HiDnsEndEvent,
  HiConnectStartEvent,
  HiConnectEndEvent,
  HiConnectFailedEvent,
  HiSecureConnectStartEvent,
  HiSecureConnectEndEvent,
  HiConnectionAcquiredEvent,
  HiConnectionReleasedEvent,
  HiRequestHeadersStartEvent,
  HiRequestHeadersEndEvent,
  HiRequestBodyStartEvent,
  HiRequestBodyEndEvent,
  HiResponseHeadersStartEvent,
  HiResponseHeadersEndEvent,
  HiResponseBodyStartEvent,
  HiResponseBodyEndEvent,
  HiRequestFailedEvent,
  HiResponseFailedEvent,
  HiEventListener
} from '../../main/ets/hihttp/event/HiEventListener';
import { HiCall, HiCallTimeout, HiCallback } from '../../main/ets/hihttp/call/HiCall';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

function cannedResponse(request: HiRequest): HiResponse {
  return new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
    .request(request)
    .code(200)
    .headers(HiHeaders.of([]))
    .body(HiResponseBody.empty())
    .build();
}

class DummyCall implements HiCall {
  private readonly req: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/')).build();

  request(): HiRequest {
    return this.req;
  }

  async execute(): Promise<HiResponse> {
    return cannedResponse(this.req);
  }

  enqueue(_callback: HiCallback): void {
  }

  isExecuted(): boolean {
    return false;
  }

  isCanceled(): boolean {
    return false;
  }

  cancel(): void {
  }

  timeout(): HiCallTimeout {
    return new HiCallTimeout(0, 0, 0, 0);
  }

  clone(): HiCall {
    return this;
  }

  eventListener(): HiEventListener {
    return new HiEventListenerAdapter();
  }
}

export default function hiEventListenerTest() {
  describe('HiEventListenerAdapter', () => {
    it('noOp_doesNotThrow', 0, () => {
      const listener: HiEventListenerAdapter = new HiEventListenerAdapter();
      const call: HiCall = new DummyCall();
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const response: HiResponse = cannedResponse(call.request());
      listener.callStart(new HiCallStartEvent(call, 0));
      listener.callEnd(new HiCallEndEvent(call, 0));
      listener.callFailed(new HiCallFailedEvent(call, 0, new Error('test')));
      listener.dnsStart(new HiDnsStartEvent(call, 0, 'example.com'));
      listener.dnsEnd(new HiDnsEndEvent(call, 0, 'example.com'));
      listener.connectStart(new HiConnectStartEvent(call, 0, url));
      listener.connectEnd(new HiConnectEndEvent(call, 0, url));
      listener.connectFailed(new HiConnectFailedEvent(call, 0, url, new Error('fail')));
      listener.secureConnectStart(new HiSecureConnectStartEvent(call, 0));
      listener.secureConnectEnd(new HiSecureConnectEndEvent(call, 0));
      listener.connectionAcquired(new HiConnectionAcquiredEvent(call, 0));
      listener.connectionReleased(new HiConnectionReleasedEvent(call, 0));
      listener.requestHeadersStart(new HiRequestHeadersStartEvent(call, 0));
      listener.requestHeadersEnd(new HiRequestHeadersEndEvent(call, 0));
      listener.requestBodyStart(new HiRequestBodyStartEvent(call, 0));
      listener.requestBodyEnd(new HiRequestBodyEndEvent(call, 0));
      listener.responseHeadersStart(new HiResponseHeadersStartEvent(call, 0));
      listener.responseHeadersEnd(new HiResponseHeadersEndEvent(call, 0, response));
      listener.responseBodyStart(new HiResponseBodyStartEvent(call, 0));
      listener.responseBodyEnd(new HiResponseBodyEndEvent(call, 0));
      listener.requestFailed(new HiRequestFailedEvent(call, 0, new Error('fail')));
      listener.responseFailed(new HiResponseFailedEvent(call, 0, new Error('fail')));
      expect(true).assertTrue();
    });
  });

  describe('HiNoOpEventListenerFactory', () => {
    it('create_returnsAdapter', 0, () => {
      const factory: HiNoOpEventListenerFactory = new HiNoOpEventListenerFactory();
      const listener: HiEventListener = factory.create(new DummyCall());
      expect(listener instanceof HiEventListenerAdapter).assertTrue();
    });
  });

  describe('HiCallEvent', () => {
    it('callStartEvent_hasTimestamp', 0, () => {
      const call: HiCall = new DummyCall();
      const event: HiCallStartEvent = new HiCallStartEvent(call, 12345);
      expect(event.timestamp).assertEqual(12345);
      expect(event.call === call).assertTrue();
    });

    it('callFailedEvent_hasError', 0, () => {
      const err: Error = new Error('boom');
      const event: HiCallFailedEvent = new HiCallFailedEvent(new DummyCall(), 0, err);
      expect(event.error.message).assertEqual('boom');
    });

    it('dnsStartEvent_hasHostname', 0, () => {
      const event: HiDnsStartEvent = new HiDnsStartEvent(new DummyCall(), 0, 'example.com');
      expect(event.hostname).assertEqual('example.com');
    });
  });
}
