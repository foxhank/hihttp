import { HiSha256 } from '../util/HiSha256';
import { HiMediaType } from '../headers/HiMediaType';
import { HiBodyText } from '../util/HiBodyText';

export class HiRequestBody {
  readonly mediaType: HiMediaType | undefined = undefined;
  readonly contentLength: number = -1;
  private readonly data_: Uint8Array;
  private decodedContent_: string | undefined = undefined;

  constructor(mediaType: HiMediaType | undefined, data: Uint8Array, contentLength: number = data.length) {
    this.mediaType = mediaType;
    this.data_ = data;
    this.contentLength = contentLength;
  }

  // 懒 UTF-8 解码：内部唯一存储是字节，文本场景按需解码并缓存
  get content(): string {
    if (this.decodedContent_ === undefined) {
      this.decodedContent_ = HiBodyText.decode(this.mediaType, this.data_);
    }
    return this.decodedContent_;
  }

  // 原始字节（内部存储的引用，调用方不得改写）
  bytes(): Uint8Array {
    return this.data_;
  }

  static create(mediaType: HiMediaType | undefined, content: string): HiRequestBody;
  static create(mediaType: HiMediaType | undefined, data: Uint8Array, offset?: number, byteCount?: number): HiRequestBody;
  static create(mediaType: HiMediaType | undefined, source: string | Uint8Array, offset: number = 0, byteCount?: number): HiRequestBody {
    if (typeof source === 'string') {
      return new HiRequestBody(HiBodyText.type(mediaType), HiBodyText.encode(mediaType, source));
    }
    const size: number = byteCount ?? source.length;
    if (!Number.isInteger(offset) || !Number.isInteger(size) || offset < 0 || size < 0 || offset > source.length - size) {
      throw new Error('offset/count out of range');
    }
    return new HiRequestBody(mediaType, source.subarray(offset, offset + size));
  }

  static createEmpty(): HiRequestBody {
    return new HiRequestBody(undefined, new Uint8Array(0));
  }

  sha256(): Uint8Array {
    const hex: string = HiSha256.sha256Hex(this.writeTo());
    const digest: Uint8Array = new Uint8Array(32);
    for (let i: number = 0; i < digest.length; i++) { digest[i] = parseInt(hex.substring(i * 2, i * 2 + 2), 16); }
    return digest;
  }

  isOneShot(): boolean {
    return false;
  }

  isDuplex(): boolean {
    return false;
  }

  contentType(): string {
    if (this.mediaType !== undefined) {
      return this.mediaType.toString();
    }
    return '';
  }

  writeTo(): Uint8Array {
    return this.data_;
  }
}
