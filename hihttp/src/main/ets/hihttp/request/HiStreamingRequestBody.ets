import { HiRequestBody } from './HiRequestBody';
import { HiMediaType } from '../headers/HiMediaType';

export interface HiUploadSource {
  // Fill at most target.byteLength bytes. For a nonempty target, zero means final EOF.
  readInto(target: ArrayBuffer): Promise<number>;
  // Must release the underlying resource and unblock an outstanding read; called at most once.
  close(): void;
}

export class HiUploadReader {
  private source?: HiUploadSource;
  private closed: boolean = false;
  private reading: boolean = false;
  private bytesRead: number = 0;

  private readonly openSource: () => HiUploadSource;
  private readonly length: number;
  constructor(openSource: () => HiUploadSource, length: number) {
    this.openSource = openSource;
    this.length = length;
  }

  async read(target: ArrayBuffer): Promise<number> {
    if (this.closed) { throw new Error('upload closed'); }
    if (this.reading) { throw new Error('concurrent upload read'); }
    if (target.byteLength === 0) { return 0; }
    this.reading = true;
    try {
      if (this.source === undefined) { this.source = this.openSource(); }
      const count: number = await this.source.readInto(target);
      if (this.closed) { throw new Error('upload closed'); }
      if (!Number.isSafeInteger(count) || count < 0 || count > target.byteLength) { throw new Error('invalid upload byte count'); }
      this.bytesRead += count;
      if (this.length >= 0 && (this.bytesRead > this.length || (count === 0 && this.bytesRead !== this.length))) {
        throw new Error('upload length differs from declared Content-Length');
      }
      return count;
    } finally {
      this.reading = false;
    }
  }

  close(): void {
    if (this.closed) { return; }
    this.closed = true;
    this.source?.close();
  }
}

export class HiStreamingRequestBody extends HiRequestBody {
  private used: boolean = false;
  private readonly openSource: () => HiUploadSource;
  private readonly replayable: boolean;
  constructor(mediaType: HiMediaType | undefined, length: number,
    openSource: () => HiUploadSource, replayable: boolean = false) {
    super(mediaType, new Uint8Array(0), length);
    this.openSource = openSource;
    this.replayable = replayable;
    if (!Number.isSafeInteger(length) || length < -1) { throw new Error('invalid upload length'); }
  }

  isOneShot(): boolean { return !this.replayable; }
  openReader(): HiUploadReader {
    if (!this.replayable && this.used) { throw new Error('one-shot upload already used'); }
    this.used = true;
    return new HiUploadReader(this.openSource, this.contentLength);
  }

  get content(): string { throw new Error('Streaming body is not buffered'); }
  bytes(): Uint8Array { throw new Error('Streaming body is not buffered'); }
  writeTo(): Uint8Array { throw new Error('Streaming body requires an asynchronous sink'); }
}
