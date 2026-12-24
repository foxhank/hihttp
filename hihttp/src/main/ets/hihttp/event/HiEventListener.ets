import { HiCall } from '../call/HiCall';
import { HiUrl } from '../url/HiUrl';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';

export class HiCallEvent {
  readonly call: HiCall;
  readonly timestamp: number;

  constructor(call: HiCall, timestamp: number) {
    this.call = call;
    this.timestamp = timestamp;
  }
}

export class HiCallStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiCallEndEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiCallFailedEvent extends HiCallEvent {
  readonly error: Error;
  constructor(call: HiCall, timestamp: number, error: Error) {
    super(call, timestamp);
    this.error = error;
  }
}

export class HiDnsStartEvent extends HiCallEvent {
  readonly hostname: string;
  constructor(call: HiCall, timestamp: number, hostname: string) {
    super(call, timestamp);
    this.hostname = hostname;
  }
}

export class HiDnsEndEvent extends HiCallEvent {
  readonly hostname: string;
  constructor(call: HiCall, timestamp: number, hostname: string) {
    super(call, timestamp);
    this.hostname = hostname;
  }
}

export class HiConnectStartEvent extends HiCallEvent {
  readonly url: HiUrl;
  constructor(call: HiCall, timestamp: number, url: HiUrl) {
    super(call, timestamp);
    this.url = url;
  }
}

export class HiConnectEndEvent extends HiCallEvent {
  readonly url: HiUrl;
  constructor(call: HiCall, timestamp: number, url: HiUrl) {
    super(call, timestamp);
    this.url = url;
  }
}

export class HiConnectFailedEvent extends HiCallEvent {
  readonly url: HiUrl;
  readonly error: Error;
  constructor(call: HiCall, timestamp: number, url: HiUrl, error: Error) {
    super(call, timestamp);
    this.url = url;
    this.error = error;
  }
}

export class HiSecureConnectStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiSecureConnectEndEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiConnectionAcquiredEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiConnectionReleasedEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiRequestHeadersStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiRequestHeadersEndEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiRequestBodyStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiRequestBodyEndEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiResponseHeadersStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiResponseHeadersEndEvent extends HiCallEvent {
  readonly response: HiResponse;
  constructor(call: HiCall, timestamp: number, response: HiResponse) {
    super(call, timestamp);
    this.response = response;
  }
}

export class HiResponseBodyStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiResponseBodyEndEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiRequestFailedEvent extends HiCallEvent {
  readonly error: Error;
  constructor(call: HiCall, timestamp: number, error: Error) {
    super(call, timestamp);
    this.error = error;
  }
}

export class HiResponseFailedEvent extends HiCallEvent {
  readonly error: Error;
  constructor(call: HiCall, timestamp: number, error: Error) {
    super(call, timestamp);
    this.error = error;
  }
}

export class HiDispatcherQueueStartEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiDispatcherQueueEndEvent extends HiCallEvent {
  constructor(call: HiCall, timestamp: number) {
    super(call, timestamp);
  }
}

export class HiProxySelectStartEvent extends HiCallEvent {
  readonly url: HiUrl;
  constructor(call: HiCall, timestamp: number, url: HiUrl) {
    super(call, timestamp);
    this.url = url;
  }
}

export class HiProxySelectEndEvent extends HiCallEvent {
  readonly url: HiUrl;
  constructor(call: HiCall, timestamp: number, url: HiUrl) {
    super(call, timestamp);
    this.url = url;
  }
}

export class HiSatisfactionFailedEvent extends HiCallEvent {
  readonly response: HiResponse;
  constructor(call: HiCall, timestamp: number, response: HiResponse) {
    super(call, timestamp);
    this.response = response;
  }
}

export interface HiEventListener {
  canceled?(event: HiCallEvent): void;
  callStart(event: HiCallStartEvent): void;
  callEnd(event: HiCallEndEvent): void;
  callFailed(event: HiCallFailedEvent): void;
  dnsStart(event: HiDnsStartEvent): void;
  dnsEnd(event: HiDnsEndEvent): void;
  connectStart(event: HiConnectStartEvent): void;
  connectEnd(event: HiConnectEndEvent): void;
  connectFailed(event: HiConnectFailedEvent): void;
  secureConnectStart(event: HiSecureConnectStartEvent): void;
  secureConnectEnd(event: HiSecureConnectEndEvent): void;
  connectionAcquired(event: HiConnectionAcquiredEvent): void;
  connectionReleased(event: HiConnectionReleasedEvent): void;
  requestHeadersStart(event: HiRequestHeadersStartEvent): void;
  requestHeadersEnd(event: HiRequestHeadersEndEvent): void;
  requestBodyStart(event: HiRequestBodyStartEvent): void;
  requestBodyEnd(event: HiRequestBodyEndEvent): void;
  responseHeadersStart(event: HiResponseHeadersStartEvent): void;
  responseHeadersEnd(event: HiResponseHeadersEndEvent): void;
  responseBodyStart(event: HiResponseBodyStartEvent): void;
  responseBodyEnd(event: HiResponseBodyEndEvent): void;
  requestFailed(event: HiRequestFailedEvent): void;
  responseFailed(event: HiResponseFailedEvent): void;
  dispatcherQueueStart(event: HiDispatcherQueueStartEvent): void;
  dispatcherQueueEnd(event: HiDispatcherQueueEndEvent): void;
  proxySelectStart(event: HiProxySelectStartEvent): void;
  proxySelectEnd(event: HiProxySelectEndEvent): void;
  satisfactionFailed(event: HiSatisfactionFailedEvent): void;
}

export class HiEventListenerAdapter implements HiEventListener {
  canceled(_event: HiCallEvent): void {}
  callStart(_event: HiCallStartEvent): void {}
  callEnd(_event: HiCallEndEvent): void {}
  callFailed(_event: HiCallFailedEvent): void {}
  dnsStart(_event: HiDnsStartEvent): void {}
  dnsEnd(_event: HiDnsEndEvent): void {}
  connectStart(_event: HiConnectStartEvent): void {}
  connectEnd(_event: HiConnectEndEvent): void {}
  connectFailed(_event: HiConnectFailedEvent): void {}
  secureConnectStart(_event: HiSecureConnectStartEvent): void {}
  secureConnectEnd(_event: HiSecureConnectEndEvent): void {}
  connectionAcquired(_event: HiConnectionAcquiredEvent): void {}
  connectionReleased(_event: HiConnectionReleasedEvent): void {}
  requestHeadersStart(_event: HiRequestHeadersStartEvent): void {}
  requestHeadersEnd(_event: HiRequestHeadersEndEvent): void {}
  requestBodyStart(_event: HiRequestBodyStartEvent): void {}
  requestBodyEnd(_event: HiRequestBodyEndEvent): void {}
  responseHeadersStart(_event: HiResponseHeadersStartEvent): void {}
  responseHeadersEnd(_event: HiResponseHeadersEndEvent): void {}
  responseBodyStart(_event: HiResponseBodyStartEvent): void {}
  responseBodyEnd(_event: HiResponseBodyEndEvent): void {}
  requestFailed(_event: HiRequestFailedEvent): void {}
  responseFailed(_event: HiResponseFailedEvent): void {}
  dispatcherQueueStart(_event: HiDispatcherQueueStartEvent): void {}
  dispatcherQueueEnd(_event: HiDispatcherQueueEndEvent): void {}
  proxySelectStart(_event: HiProxySelectStartEvent): void {}
  proxySelectEnd(_event: HiProxySelectEndEvent): void {}
  satisfactionFailed(_event: HiSatisfactionFailedEvent): void {}
}

export interface HiEventListenerFactory {
  create(call: HiCall): HiEventListener;
}

export class HiNoOpEventListenerFactory implements HiEventListenerFactory {
  create(_call: HiCall): HiEventListener {
    return new HiEventListenerAdapter();
  }
}
