import { HiMediaType } from '../headers/HiMediaType';
import { HiBodyText } from '../util/HiBodyText';

export class HiResponseBody {
  readonly mediaType: HiMediaType | undefined;
  private readonly data_: Uint8Array;
  private position: number = 0;
  private readonly transportBody: boolean;
  private closed: boolean = false;

  constructor(mediaType: HiMediaType | undefined, data: Uint8Array, transportBody: boolean = false) {
    this.transportBody = transportBody;
    this.mediaType = mediaType;
    this.data_ = data.slice();
  }

  contentType(): HiMediaType | undefined {
    return this.mediaType;
  }

  get content(): string {
    return this.string();
  }

  // A memory factory wraps an Okio-like buffer: close does not discard unread bytes.
  // Transport bodies, on the other hand, cannot be read after consumption or close.
  private remaining(): Uint8Array {
    if (this.transportBody && this.closed) { throw new Error('response body is closed'); }
    return this.data_.subarray(this.position);
  }

  peekBytes(limit: number = this.data_.length): Uint8Array {
    if (!Number.isInteger(limit) || limit < 0) { throw new Error('invalid byte count'); }
    return this.remaining().slice(0, limit);
  }

  private consume(): Uint8Array {
    const remainder: Uint8Array = this.remaining();
    this.position = this.data_.length;
    this.close();
    return remainder;
  }

  string(): string {
    return HiBodyText.decode(this.mediaType, this.consume());
  }

  bytes(): Uint8Array {
    const bytes: Uint8Array = this.consume();
    if (bytes.length !== this.contentLength()) {
      throw new Error('Content-Length (' + this.contentLength() + ') and stream length (' + bytes.length + ') disagree');
    }
    return bytes.slice();
  }

  contentLength(): number {
    return this.data_.length;
  }

  // 十六进制小写形式（每字节两位）。与 OkHttp byteString()（原始字节容器）语义不同，
  // 命名为 toHexString 以避免误用
  toHexString(): string {
    const hex: string[] = [];
    const digits: string = '0123456789abcdef';
    const bytes: Uint8Array = this.bytes();
    for (let i: number = 0; i < bytes.length; i++) {
      const b: number = bytes[i];
      hex.push(digits[(b >> 4) & 0x0F]);
      hex.push(digits[b & 0x0F]);
    }
    return hex.join('');
  }

  close(): void {
    this.closed = true;
  }

  isClosed(): boolean {
    return this.closed;
  }

  static create(mediaType: HiMediaType | undefined, content: string): HiResponseBody {
    return new HiResponseBody(HiBodyText.type(mediaType), HiBodyText.encode(mediaType, content));
  }

  static createFromBytes(mediaType: HiMediaType | undefined, data: Uint8Array): HiResponseBody {
    return new HiResponseBody(mediaType, data);
  }

  static empty(): HiResponseBody {
    return new HiResponseBody(undefined, new Uint8Array(0));
  }
}
