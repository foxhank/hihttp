import { HiRequestBody } from './HiRequestBody';
import { HiMediaType } from '../headers/HiMediaType';
import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiUrlCodec } from '../url/HiUrlCodec';

export class HiMultipartBody extends HiRequestBody {
  readonly boundary: string = '';
  private readonly entries: HiMultipartPart[];
  get parts(): HiMultipartPart[] { return this.entries.slice(); }
  readonly type: HiMediaType;

  constructor(boundary: string, parts: HiMultipartPart[], contentType: HiMediaType) {
    super(HiMediaType.get(contentType.toString() + '; boundary=' + boundary), new Uint8Array(0),
      HiMultipartBody.measure(boundary, parts));
    this.boundary = boundary;
    this.entries = parts.slice();
    this.type = contentType;
  }

  size(): number {
    return this.entries.length;
  }

  part(index: number): HiMultipartPart {
    if (!Number.isInteger(index) || index < 0 || index >= this.entries.length) { throw new Error('Index out of bounds'); }
    return this.entries[index];
  }

  contentType(): string {
    return this.type.toString() + '; boundary=' + this.boundary;
  }

  isOneShot(): boolean { return this.entries.some((p: HiMultipartPart): boolean => p.body.isOneShot()); }
  get content(): string { return HiUrlCodec.utf8BytesToString(this.writeTo()); }
  bytes(): Uint8Array { return this.writeTo(); }
  writeTo(): Uint8Array { return HiMultipartBody.buildContent(this.boundary, this.entries); }

  private static prefix(boundary: string, part: HiMultipartPart): string {
    let result: string = '--' + boundary + '\r\n';
    const headers: HiHeaders = part.headers;
    for (let i: number = 0; i < headers.size; i++) {
      result += headers.name(i) + ': ' + headers.value(i) + '\r\n';
    }
    const type: string = part.body.contentType();
    if (type.length > 0) { result += 'Content-Type: ' + type + '\r\n'; }
    return result + '\r\n';
  }

  private static measure(boundary: string, parts: HiMultipartPart[]): number {
    let size: number = HiUrlCodec.utf8BytesOf('--' + boundary + '--\r\n').length;
    for (const part of parts) {
      if (part.body.contentLength < 0) { return -1; }
      size += HiUrlCodec.utf8BytesOf(HiMultipartBody.prefix(boundary, part)).length + part.body.contentLength + 2;
    }
    return size;
  }

  // 字节级拼接：part body 可能是任意二进制，字符串级拼接会经 UTF-8 强解失真。
  // 文本段（boundary 行、part 头）各编码一次，part body 直接取其字节段。
  private static buildContent(boundary: string, parts: HiMultipartPart[]): Uint8Array {
    const segments: Uint8Array[] = [];
    let total: number = 0;
    const pushText: (text: string) => void = (text: string): void => {
      const encoded: Uint8Array = HiUrlCodec.utf8BytesOf(text);
      segments.push(encoded);
      total += encoded.length;
    };
    for (let i: number = 0; i < parts.length; i++) {
      pushText(HiMultipartBody.prefix(boundary, parts[i]));
      const bodyBytes: Uint8Array = parts[i].body.writeTo();
      segments.push(bodyBytes);
      total += bodyBytes.length;
      pushText('\r\n');
    }
    pushText('--' + boundary + '--\r\n');

    const result: Uint8Array = new Uint8Array(total);
    let offset: number = 0;
    for (let k: number = 0; k < segments.length; k++) {
      result.set(segments[k], offset);
      offset += segments[k].length;
    }
    return result;
  }

  // 惰性 getter：静态字段初始化器在模块加载时立即求值，跨类调用未初始化的
  // HiMediaType 会抛 ReferenceError；推迟到首次访问（运行时）则安全。
  static get MIXED(): HiMediaType { return HiMediaType.get('multipart/mixed'); }
  static get ALTERNATIVE(): HiMediaType { return HiMediaType.get('multipart/alternative'); }
  static get DIGEST(): HiMediaType { return HiMediaType.get('multipart/digest'); }
  static get PARALLEL(): HiMediaType { return HiMediaType.get('multipart/parallel'); }
  static get FORM(): HiMediaType { return HiMediaType.get('multipart/form-data'); }
}

export class HiMultipartPart {
  readonly headers: HiHeaders;
  readonly body: HiRequestBody;

  constructor(headers: HiHeaders, body: HiRequestBody) {
    if (headers.get('Content-Type') !== undefined || headers.get('Content-Length') !== undefined) {
      throw new Error('Unexpected multipart Content-Type or Content-Length header');
    }
    this.headers = headers;
    this.body = body;
  }

  static create(headers: HiHeaders, body: HiRequestBody): HiMultipartPart {
    return new HiMultipartPart(headers, body);
  }

  static createFormData(name: string, value: string): HiMultipartPart {
    const h: HiHeaders = new HiHeadersBuilder()
      .addUnsafeNonAscii('Content-Disposition', 'form-data; name="' + escapeQuotedHeaderValue(name) + '"')
      .build();
    return new HiMultipartPart(h, new HiRequestBody(undefined, HiUrlCodec.utf8BytesOf(value)));
  }

  static createFormDataWithFile(name: string, filename: string, body: HiRequestBody): HiMultipartPart {
    const h: HiHeaders = new HiHeadersBuilder()
      .addUnsafeNonAscii('Content-Disposition', 'form-data; name="' + escapeQuotedHeaderValue(name)
        + '"; filename="' + escapeQuotedHeaderValue(filename) + '"')
      .build();
    return new HiMultipartPart(h, body);
  }
}

// 引号值内的 '"' 转义为 %22（对齐 OkHttp appendQuoted），防止注入破坏 part 结构。
// 内部工具：仅供 multipart 模块内共享，不进入公共导出面
export function escapeQuotedHeaderValue(value: string): string {
  return value.replace(/"/g, '%22').replace(/\r/g, '%0D').replace(/\n/g, '%0A');
}
