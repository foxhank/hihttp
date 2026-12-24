import { HiMediaType } from '../headers/HiMediaType';
import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiRequestBody } from './HiRequestBody';
import { HiUrlCodec } from '../url/HiUrlCodec';

// RFC 2046 multipart 字节级解析：part body 以原始字节产出，二进制内容无损
export class HiMultipartReader {
  private readonly data: Uint8Array;
  private readonly delimiterBytes: Uint8Array;
  private pos: number = 0;
  private done: boolean = false;

  constructor(boundary: string, content: string);
  constructor(boundary: string, content: Uint8Array);
  constructor(boundary: string, content: string | Uint8Array) {
    if (typeof content === 'string') {
      this.data = HiUrlCodec.utf8BytesOf(content);
    } else {
      this.data = content;
    }
    this.delimiterBytes = HiUrlCodec.utf8BytesOf('--' + boundary);
  }

  close(): void { this.closed = true; }

  private closed: boolean = false;
  private started: boolean = false;

  private boundaryFrom(from: number, first: boolean): number {
    let index: number = from;
    while ((index = HiMultipartReader.indexOf(this.data, this.delimiterBytes, index)) !== -1) {
      if ((first && index === 0) || (index >= from + 2 && this.data[index - 2] === 13 && this.data[index - 1] === 10)) {
        return index;
      }
      index++;
    }
    throw new Error('Unexpected EOF in multipart body');
  }

  private consumeBoundary(index: number): void {
    this.pos = index + this.delimiterBytes.length;
    if (this.data[this.pos] === 45 && this.data[this.pos + 1] === 45) {
      if (!this.started) { throw new Error('expected at least 1 part'); }
      this.done = true;
      return;
    }
    while (this.data[this.pos] === 32 || this.data[this.pos] === 9) { this.pos++; }
    if (this.data[this.pos] !== 13 || this.data[this.pos + 1] !== 10) { throw new Error('Invalid multipart boundary'); }
    this.pos += 2;
  }

  nextPart(): HiMultipartReaderPart | undefined {
    if (this.closed) { throw new Error('closed'); }
    if (this.done) { return undefined; }
    if (!this.started) {
      this.consumeBoundary(this.boundaryFrom(0, true));
      this.started = true;
    }
    const headers: HiHeadersBuilder = new HiHeadersBuilder();
    // 头部按行读取，空行结束
    while (this.pos < this.data.length) {
      const lineEnd: number = this.findLineEnd();
      const line: string = HiUrlCodec.utf8BytesToString(this.data.slice(this.pos, lineEnd)).trim();
      this.pos = lineEnd;
      this.skipLineEnding();
      if (line.length === 0) {
        break;
      }
      const colonIdx: number = line.indexOf(':');
      if (colonIdx !== -1) {
        headers.addLenient(line.substring(0, colonIdx).trim(), line.substring(colonIdx + 1).trim());
      }
    }

    // body 到下一个 boundary 为止（去掉 CRLF，boundary 前的换行属于分隔符）
    const nextBoundary: number = this.boundaryFrom(this.pos, false);
    const bodyBytes: Uint8Array = this.data.slice(this.pos, nextBoundary - 2);
    this.consumeBoundary(nextBoundary);

    const body: HiRequestBody = HiRequestBody.create(HiMediaType.OCTET_STREAM, bodyBytes);
    return new HiMultipartReaderPart(headers.build(), body);
  }

  private findLineEnd(): number {
    let i: number = this.pos;
    while (i < this.data.length) {
      if (this.data[i] === 0x0D || this.data[i] === 0x0A) {
        return i;
      }
      i++;
    }
    return this.data.length;
  }

  private skipLineEnding(): void {
    if (this.pos < this.data.length && this.data[this.pos] === 0x0D) {
      this.pos++;
    }
    if (this.pos < this.data.length && this.data[this.pos] === 0x0A) {
      this.pos++;
    }
  }

  private static indexOf(data: Uint8Array, pattern: Uint8Array, from: number): number {
    if (pattern.length === 0 || data.length < pattern.length) {
      return -1;
    }
    const last: number = data.length - pattern.length;
    for (let i: number = Math.max(from, 0); i <= last; i++) {
      let matched: boolean = true;
      for (let j: number = 0; j < pattern.length; j++) {
        if (data[i + j] !== pattern[j]) {
          matched = false;
          break;
        }
      }
      if (matched) {
        return i;
      }
    }
    return -1;
  }
}

export class HiMultipartReaderPart {
  readonly headers: HiHeaders;
  readonly body: HiRequestBody;

  constructor(headers: HiHeaders, body: HiRequestBody) {
    this.headers = headers;
    this.body = body;
  }
}
