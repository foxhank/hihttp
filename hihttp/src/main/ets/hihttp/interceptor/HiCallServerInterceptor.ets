import { HiStreamingRequestBody, HiUploadReader } from '../request/HiStreamingRequestBody';
import { HiDownloadController, HiDownloadExchange, HiExternalBody } from '../response/HiDownload';
import { HiTlsPolicy } from '../ssl/HiTlsPolicy';
import { HiProxy } from '../connection/HiProxy';
import { HiCertificatePinner } from '../ssl/HiCertificatePinner';
import { HiInterceptor } from './HiInterceptor';
import { HiChain } from './HiInterceptor';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiResponseBuilder } from '../response/HiResponse';
import { HiResponseBody } from '../response/HiResponseBody';
import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';
import { HiMediaType } from '../headers/HiMediaType';
import { HiProtocol } from '../protocol/HiProtocol';
import { HiRealCall } from '../call/HiRealCall';
import { HiCall } from '../call/HiCall';
import {
  HiEventListener,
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
  HiResponseFailedEvent
} from '../event/HiEventListener';
import { rcp } from '@kit.RemoteCommunicationKit';

export class HiCallServerInterceptor implements HiInterceptor {
  private readonly session: rcp.Session;

  private readonly download?: HiDownloadController;
  private readonly tlsPolicy?: HiTlsPolicy;
  private readonly proxy: HiProxy;
  private readonly pinner: HiCertificatePinner;
  constructor(session: rcp.Session, proxy: HiProxy = HiProxy.SYSTEM,
    pinner: HiCertificatePinner = new HiCertificatePinner(), tlsPolicy?: HiTlsPolicy, download?: HiDownloadController) {
    this.download = download;
    this.tlsPolicy = tlsPolicy;
    this.proxy = proxy;
    this.pinner = pinner;
    this.session = session;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    const request: HiRequest = chain.request();
    const startTime: number = Date.now();
    const listener: HiEventListener = chain.eventListener();

    if (chain.call().isCanceled()) {
      throw new Error('Canceled');
    }

    const call: HiCall = chain.call();
    const realCall: HiRealCall | undefined = call instanceof HiRealCall ? call : undefined;

    // rcp 不暴露连接级挂点，acquired/released 以 fetch 调用前后近似
    listener.connectionAcquired(new HiConnectionAcquiredEvent(call, Date.now()));
    listener.requestHeadersStart(new HiRequestHeadersStartEvent(call, Date.now()));
    let rcpRequest: rcp.Request;
    let target: HiDownloadExchange | undefined;
    let upload: HiUploadReader | undefined;
    try {
      if (request.body instanceof HiStreamingRequestBody) { upload = request.body.openReader(); }
      rcpRequest = HiCallServerInterceptor.toRcpRequest(request, chain, upload, this.proxy, this.pinner, this.tlsPolicy);
      if (this.download !== undefined) {
        target = this.download.open();
        rcpRequest.destination = { kind: 'stream', stream: target };
      }
    } catch (e) {
      upload?.close();
      const err: Error = e instanceof Error ? e : new Error('request build failed');
      listener.requestHeadersEnd(new HiRequestHeadersEndEvent(call, Date.now()));
      listener.requestFailed(new HiRequestFailedEvent(call, Date.now(), err));
      throw err;
    }
    listener.requestHeadersEnd(new HiRequestHeadersEndEvent(call, Date.now()));

    const hasBody: boolean = request.body !== undefined;
    if (realCall !== undefined) {
      // 登记底层请求供 cancel() 精确取消
      realCall.setActiveRcpRequest(rcpRequest, upload, target);
    }

    listener.responseHeadersStart(new HiResponseHeadersStartEvent(call, Date.now()));
    if (hasBody) {
      // rcp 不暴露 body 写入挂点，requestBodyStart/End 以 fetch 前后近似
      listener.requestBodyStart(new HiRequestBodyStartEvent(call, Date.now()));
    }
    try {
      if (call.isCanceled()) { throw new Error('Canceled'); }
      const rcpResponse: rcp.Response = await this.session.fetch(rcpRequest);
      if (hasBody) {
        listener.requestBodyEnd(new HiRequestBodyEndEvent(call, Date.now()));
      }
      const response: HiResponse = HiCallServerInterceptor.fromRcpResponse(rcpResponse, request, startTime, target);
      listener.responseHeadersEnd(new HiResponseHeadersEndEvent(call, Date.now(), response));
      listener.connectionReleased(new HiConnectionReleasedEvent(call, Date.now()));
      listener.responseBodyStart(new HiResponseBodyStartEvent(call, Date.now()));
      listener.responseBodyEnd(new HiResponseBodyEndEvent(call, Date.now()));
      return response;
    } catch (e) {
      target?.discard();
      const err: Error = e instanceof Error ? e : new Error('fetch failed');
      listener.connectionReleased(new HiConnectionReleasedEvent(call, Date.now()));
      listener.responseFailed(new HiResponseFailedEvent(call, Date.now(), err));
      throw err;
    } finally {
      if (realCall !== undefined) {
        realCall.setActiveRcpRequest(undefined);
      }
      upload?.close();
    }
  }

  static toRcpRequest(request: HiRequest, chain?: HiChain, upload?: HiUploadReader,
    proxy: HiProxy = HiProxy.SYSTEM, pinner: HiCertificatePinner = new HiCertificatePinner(), tlsPolicy?: HiTlsPolicy): rcp.Request {
    const headers: rcp.RequestHeaders = HiCallServerInterceptor.toRcpHeaders(request.headers);
    const method: rcp.HttpMethod = request.method;
    const rcpReq: rcp.Request = new rcp.Request(request.url.toString(), method, headers);

    if (upload !== undefined) {
      rcpReq.content = new rcp.UploadFromStream(upload);
    } else if (request.body !== undefined) {
      // slice 拷贝出精确长度的 buffer：用户可能传入 subarray（底层 buffer 更大且偏移非 0）
      const data: Uint8Array = request.body.writeTo();
      rcpReq.content = data.slice().buffer;
    }

    const transfer: rcp.TransferConfiguration = { autoRedirect: false };
    if (chain !== undefined) {
      const timeout: rcp.Timeout = {
        connectMs: chain.connectTimeoutMillis(), transferMs: chain.readTimeoutMillis()
      };
      transfer.timeout = timeout;
    }
    const config: rcp.Configuration = { transfer: transfer, proxy: proxy.toRcp() };
    const pins: rcp.CertificatePinning[] = pinner.forRequest(request.url);
    if (request.url.isHttps && (tlsPolicy !== undefined || pins.length > 0)) {
      const security: rcp.SecurityConfiguration = {};
      if (pins.length > 0) { security.certificatePinning = pins; }
      if (tlsPolicy !== undefined) { security.tlsRange = tlsPolicy.toRcp(); }
      config.security = security;
    }
    rcpReq.configuration = config;
    return rcpReq;
  }

  static fromRcpResponse(rcpResp: rcp.Response, request: HiRequest, startTime: number, target?: HiDownloadExchange): HiResponse {
    const code: number = rcpResp.statusCode;
    const headers: HiHeaders = HiCallServerInterceptor.fromRcpHeaders(rcpResp.headers);
    const bodyData: Uint8Array = HiCallServerInterceptor.bodyBytesFrom(rcpResp.body);
    const mediaType: HiMediaType | undefined = HiCallServerInterceptor.mediaTypeFromHeaders(headers);
    const responseBody: HiResponseBody = target === undefined ? new HiResponseBody(mediaType, bodyData, true) : new HiExternalBody(mediaType, target);
    const protocol: HiProtocol = HiCallServerInterceptor.protocolFromRcp(rcpResp.httpVersion);
    const message: string = rcpResp.reasonPhrase !== undefined ? rcpResp.reasonPhrase : '';

    return new HiResponseBuilder()
      .request(request)
      .protocol(protocol)
      .code(code)
      .message(message)
      .headers(headers)
      .body(responseBody)
      .sentRequestAtMillis(startTime)
      .receivedResponseAtMillis(Date.now())
      .build();
  }

  static bodyBytesFrom(rcpBody: ArrayBuffer | undefined): Uint8Array {
    if (rcpBody === undefined) {
      return new Uint8Array(0);
    }
    return new Uint8Array(rcpBody);
  }

  // rcp 的 httpVersion 仅在 API 5.0.0+ 提供，低版本返回 undefined 时回退 HTTP/1.1
  static protocolFromRcp(version: string | undefined): HiProtocol {
    if (version === undefined) {
      return HiProtocol.HTTP_1_1;
    }
    if (version === 'HTTP/1.0') {
      return HiProtocol.HTTP_1_0;
    }
    if (version === 'HTTP/2' || version === 'h2') {
      return HiProtocol.HTTP_2;
    }
    if (version === 'HTTP/3' || version.startsWith('h3')) {
      return HiProtocol.HTTP_3;
    }
    return HiProtocol.HTTP_1_1;
  }

  static mediaTypeFromHeaders(headers: HiHeaders): HiMediaType | undefined {
    const value: string | undefined = headers.get('Content-Type');
    if (value === undefined || value.length === 0) {
      return undefined;
    }
    try {
      return HiMediaType.parse(value);
    } catch (e) {
      return undefined;
    }
  }

  private static toRcpHeaders(headers: HiHeaders): rcp.RequestHeaders {
    const result: rcp.RequestHeaders = {};
    const names: string[] = headers.names();
    for (let i: number = 0; i < names.length; i++) {
      const values: string[] = headers.values(names[i]);
      if (values.length === 1) {
        result[names[i]] = values[0];
      } else {
        result[names[i]] = values;
      }
    }
    return result;
  }

  private static fromRcpHeaders(rcpHeaders: rcp.ResponseHeaders): HiHeaders {
    const builder: HiHeadersBuilder = new HiHeadersBuilder();
    const keys: string[] = Object.keys(rcpHeaders);
    for (let i: number = 0; i < keys.length; i++) {
      const val: string | string[] | undefined = rcpHeaders[keys[i]];
      if (typeof val === 'string') {
        builder.addLenient(keys[i], val);
      } else if (Array.isArray(val)) {
        for (let j: number = 0; j < val.length; j++) {
          builder.addLenient(keys[i], val[j]);
        }
      }
    }
    return builder.build();
  }
}
