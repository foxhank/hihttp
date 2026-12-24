import { HiExternalBody } from '../response/HiDownload';
import { HiStreamingRequestBody } from '../request/HiStreamingRequestBody';
import { HiInterceptor } from '../interceptor/HiInterceptor';
import { HiChain } from '../interceptor/HiInterceptor';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiHeaders } from '../headers/HiHeaders';
import { HiUrlCodec } from '../url/HiUrlCodec';
import { HiLogLevel } from './HiLogLevel';
import { hilog } from '@kit.PerformanceAnalysisKit';

export class HiLoggingInterceptor implements HiInterceptor {
  private readonly level: HiLogLevel;
  private readonly tag: string;

  constructor(level: HiLogLevel, tag: string) {
    this.level = level;
    this.tag = tag;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    const request: HiRequest = chain.request();

    if (this.level === HiLogLevel.NONE) {
      return await chain.proceed(request);
    }

    const startTime: number = Date.now();

    if (this.level >= HiLogLevel.BASIC) {
      hilog.info(0, this.tag, '--> ' + request.method + ' ' + request.url.toString());
    }

    if (this.level >= HiLogLevel.HEADERS) {
      const headers: HiHeaders = request.headers;
      for (let i: number = 0; i < headers.size; i++) {
        hilog.info(0, this.tag, '  ' + HiLoggingInterceptor.redact(headers.name(i), headers.value(i)));
      }
    }

    if (this.level >= HiLogLevel.BODY && request.body !== undefined && !(request.body instanceof HiStreamingRequestBody) && !request.body.isOneShot() && !request.body.isDuplex()) {
      hilog.info(0, this.tag, '  Body: ' + HiLoggingInterceptor.bodyPreview(request.body.bytes(), request.body.contentType()));
    }

    const response: HiResponse = await chain.proceed(request);
    const duration: number = Date.now() - startTime;

    if (this.level >= HiLogLevel.BASIC) {
      hilog.info(0, this.tag, '<-- ' + response.code + ' ' + response.message + ' (' + duration + 'ms)');
    }

    if (this.level >= HiLogLevel.HEADERS) {
      const respHeaders: HiHeaders = response.headers;
      for (let i: number = 0; i < respHeaders.size; i++) {
        hilog.info(0, this.tag, '  ' + HiLoggingInterceptor.redact(respHeaders.name(i), respHeaders.value(i)));
      }
    }

    if (this.level >= HiLogLevel.BODY && !(response.body instanceof HiExternalBody)) {
      const respType: string = response.body.mediaType !== undefined ? response.body.mediaType.toString() : '';
      hilog.info(0, this.tag, '  Body: ' + HiLoggingInterceptor.bodyPreview(response.body.peekBytes(), respType));
    }

    return response;
  }

  static redact(name: string, value: string): string {
    const lowerName: string = name.toLowerCase();
    if (lowerName === 'authorization' || lowerName === 'proxy-authorization'
      || lowerName === 'cookie' || lowerName === 'set-cookie') {
      return name + ': REDACTED';
    }
    return name + ': ' + value;
  }

  static bodyPreview(bytes: Uint8Array, contentType: string): string {
    if (HiLoggingInterceptor.isBinaryBody(bytes, contentType)) {
      return 'binary body (' + bytes.length + ' bytes)';
    }
    return HiUrlCodec.utf8BytesToString(bytes).substring(0, 1024);
  }

  private static isBinaryBody(bytes: Uint8Array, contentType: string): boolean {
    if (contentType.length > 0) {
      const mime: string = contentType.split(';')[0].trim().toLowerCase();
      const slash: number = mime.indexOf('/');
      const type: string = slash === -1 ? mime : mime.substring(0, slash);
      const subtype: string = slash === -1 ? '' : mime.substring(slash + 1);
      if (type === 'image' || type === 'audio' || type === 'video' || type === 'font') {
        return true;
      }
      if (type === 'application') {
        if (subtype === 'octet-stream' || subtype === 'pdf' || subtype === 'zip' || subtype === 'gzip'
          || subtype === 'protobuf' || subtype === 'x-protobuf' || subtype === 'vnd.google.protobuf') {
          return true;
        }
      }
    }
    const limit: number = Math.min(bytes.length, 8000);
    for (let i: number = 0; i < limit; i++) {
      if (bytes[i] === 0) {
        return true;
      }
    }
    return false;
  }
}
