import { HiCall } from '../call/HiCall';
import { HiResponse } from './HiResponse';
import { HiResponseBody } from './HiResponseBody';
import { HiHeaders } from '../headers/HiHeaders';
import { HiMediaType } from '../headers/HiMediaType';

// A fresh staging target for each exchange. A redirect or failed exchange is discarded.
// discard() must unblock a pending write; commit() publishes the completed target.
export interface HiDownloadTarget {
  write(chunk: ArrayBuffer): Promise<void>;
  commit(): void;
  discard(): void;
}

export interface HiDownloadDestination {
  open(): HiDownloadTarget;
}

export class HiDownloadResult {
  readonly code: number;
  readonly message: string;
  readonly headers: HiHeaders;
  readonly url: string;
  readonly byteCount: number;
  constructor(response: HiResponse, count: number) {
    this.code = response.code;
    this.message = response.message;
    this.headers = response.headers;
    this.url = response.request.url.toString();
    this.byteCount = count;
  }
}

export class HiDownloadExchange {
  readonly target: HiDownloadTarget;
  count: number = 0;
  private ended: boolean = false;
  private writing: boolean = false;

  constructor(target: HiDownloadTarget) { this.target = target; }

  async write(buffer: ArrayBuffer): Promise<void> {
    if (this.ended || this.writing) { throw new Error('Invalid download write'); }
    this.writing = true;
    try {
      await this.target.write(buffer);
      if (this.ended) { throw new Error('Download discarded'); }
      this.count += buffer.byteLength;
    } finally { this.writing = false; }
  }

  discard(): void {
    if (!this.ended) { this.ended = true; this.target.discard(); }
  }

  commit(): void {
    if (this.ended || this.writing) { throw new Error('Download is not ready'); }
    this.target.commit();
    this.ended = true;
  }
}

export class HiExternalBody extends HiResponseBody {
  readonly exchange: HiDownloadExchange;
  constructor(type: HiMediaType | undefined, exchange: HiDownloadExchange) {
    super(type, new Uint8Array(0), true);
    this.exchange = exchange;
  }
  contentLength(): number { return this.exchange.count; }
  peekBytes(_limit?: number): Uint8Array { throw new Error('Body was streamed to a destination'); }
  bytes(): Uint8Array { throw new Error('Body was streamed to a destination'); }
  string(): string { throw new Error('Body was streamed to a destination'); }
  close(): void { this.exchange.discard(); super.close(); }
}

export class HiDownloadController {
  private readonly destination: HiDownloadDestination;
  private active?: HiDownloadExchange;
  private canceled: boolean = false;
  constructor(destination: HiDownloadDestination) { this.destination = destination; }

  open(): HiDownloadExchange {
    this.discard();
    if (this.canceled) { throw new Error('Canceled'); }
    this.active = new HiDownloadExchange(this.destination.open());
    return this.active;
  }
  discard(): void { this.active?.discard(); this.active = undefined; }
  cancel(): void { this.canceled = true; this.discard(); }
}

export class HiDownloadCall {
  private readonly call: HiCall;
  private readonly controller: HiDownloadController;
  private executed: boolean = false;
  constructor(call: HiCall, controller: HiDownloadController) { this.call = call; this.controller = controller; }

  cancel(): void {
    try { this.call.cancel(); } finally { this.controller.cancel(); }
  }

  async execute(): Promise<HiDownloadResult> {
    if (this.executed) { throw new Error('Call already executed'); }
    this.executed = true;
    let response: HiResponse | undefined;
    try {
      response = await this.call.execute();
      let exchange: HiDownloadExchange;
      if (response.body instanceof HiExternalBody) {
        exchange = response.body.exchange;
      } else {
        // An application interceptor returned its own buffered response without going to the network.
        exchange = this.controller.open();
        const bytes: Uint8Array = response.body.bytes();
        if (bytes.length !== 0) {
          const chunk: ArrayBuffer = new ArrayBuffer(bytes.length);
          new Uint8Array(chunk).set(bytes);
          await exchange.write(chunk);
        }
      }
      if (this.call.isCanceled()) { throw new Error('Canceled'); }
      exchange.commit();
      return new HiDownloadResult(response, exchange.count);
    } finally {
      try { response?.close(); } finally { this.controller.discard(); }
    }
  }
}
