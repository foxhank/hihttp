// HiHttp 公共 API 面（对齐 OkHttp 的 public/internal 划分）。
// 内部实现（拦截器链、缓存内部件、cookie 解析器等）不在此导出，保持演进自由。

// URL
export { HiUrl } from './src/main/ets/hihttp/url/HiUrl';
export { HiUrlBuilder } from './src/main/ets/hihttp/url/HiUrlBuilder';
export { HiUrlCodec } from './src/main/ets/hihttp/url/HiUrlCodec';

// Headers / MediaType
export { HiMediaType } from './src/main/ets/hihttp/headers/HiMediaType';
export { HiHeaders } from './src/main/ets/hihttp/headers/HiHeaders';
export { HiHeadersBuilder } from './src/main/ets/hihttp/headers/HiHeadersBuilder';

// Cookie
export { HiCookie, HiCookieBuilder } from './src/main/ets/hihttp/cookie/HiCookie';
export { HiSameSite } from './src/main/ets/hihttp/cookie/HiSameSite';
export { HiCookieJar, HiCookieJars } from './src/main/ets/hihttp/cookie/HiCookieJar';
export { HiDefaultCookieJar } from './src/main/ets/hihttp/cookie/HiDefaultCookieJar';
export { HiPersistentCookieJar } from './src/main/ets/hihttp/cookie/HiPersistentCookieJar';
export { HiCookieSerializer } from './src/main/ets/hihttp/cookie/HiCookieSerializer';

// Request / Body
export { HiTagKey } from './src/main/ets/hihttp/request/HiTagKey';
export { HiRequest, HiRequestBuilder } from './src/main/ets/hihttp/request/HiRequest';
export { HiRequestBody } from './src/main/ets/hihttp/request/HiRequestBody';
export { HiFormBody } from './src/main/ets/hihttp/request/HiFormBody';
export { HiFormBodyBuilder } from './src/main/ets/hihttp/request/HiFormBodyBuilder';
export { HiMultipartBody, HiMultipartPart } from './src/main/ets/hihttp/request/HiMultipartBody';
export { HiMultipartBodyBuilder } from './src/main/ets/hihttp/request/HiMultipartBodyBuilder';
export { HiMultipartReader, HiMultipartReaderPart } from './src/main/ets/hihttp/request/HiMultipartReader';

// Response
export { HiResponse, HiResponseBuilder } from './src/main/ets/hihttp/response/HiResponse';
export { HiResponseBody } from './src/main/ets/hihttp/response/HiResponseBody';
export { HiTrailersSource } from './src/main/ets/hihttp/response/HiTrailersSource';

// Auth
export { HiAuthenticator, HiDefaultAuthenticator } from './src/main/ets/hihttp/auth/HiAuthenticator';
export { HiChallenge } from './src/main/ets/hihttp/auth/HiChallenge';
export { HiCredentials } from './src/main/ets/hihttp/auth/HiCredentials';
export { HiRoute } from './src/main/ets/hihttp/auth/HiRoute';

// Interceptor（用户只需 HiInterceptor/HiChain，实现类为内部件）
export { HiInterceptor, HiChain } from './src/main/ets/hihttp/interceptor/HiInterceptor';

// Cache
export { HiCacheControl, HiCacheControlBuilder } from './src/main/ets/hihttp/cache/HiCacheControl';
export { HiCacheStrategy } from './src/main/ets/hihttp/cache/HiCacheStrategy';
export { HiCacheStore } from './src/main/ets/hihttp/cache/HiCacheStore';
export { HiCache, HiCacheEntry } from './src/main/ets/hihttp/cache/HiCache';
export { HiDiskCache } from './src/main/ets/hihttp/cache/HiDiskCache';

// Call / Dispatcher / Client
export { HiCall, HiCallFactory, HiCallTimeout, HiCallback } from './src/main/ets/hihttp/call/HiCall';
export { HiDispatcher } from './src/main/ets/hihttp/call/HiDispatcher';
export { HiHttpClient, HiHttpClientBuilder } from './src/main/ets/hihttp/client/HiHttpClient';

// WebSocket
export { HiWebSocket, HiWebSocketFactory, HiWebSocketListener } from './src/main/ets/hihttp/websocket/HiWebSocket';

// EventListener
export { HiEventListener, HiEventListenerAdapter, HiEventListenerFactory, HiNoOpEventListenerFactory, HiCallEvent, HiCallStartEvent, HiCallEndEvent, HiCallFailedEvent, HiDnsStartEvent, HiDnsEndEvent, HiConnectStartEvent, HiConnectEndEvent, HiConnectFailedEvent, HiSecureConnectStartEvent, HiSecureConnectEndEvent, HiConnectionAcquiredEvent, HiConnectionReleasedEvent, HiRequestHeadersStartEvent, HiRequestHeadersEndEvent, HiRequestBodyStartEvent, HiRequestBodyEndEvent, HiResponseHeadersStartEvent, HiResponseHeadersEndEvent, HiResponseBodyStartEvent, HiResponseBodyEndEvent, HiRequestFailedEvent, HiResponseFailedEvent, HiDispatcherQueueStartEvent, HiDispatcherQueueEndEvent, HiProxySelectStartEvent, HiProxySelectEndEvent, HiSatisfactionFailedEvent } from './src/main/ets/hihttp/event/HiEventListener';

// Logging / Compression
export { HiLogLevel } from './src/main/ets/hihttp/logging/HiLogLevel';
export { HiLoggingInterceptor } from './src/main/ets/hihttp/logging/HiLoggingInterceptor';
export { HiGzip } from './src/main/ets/hihttp/compression/HiGzip';

// Protocol / TLS / Connection
export { HiProtocol, HiProtocolHelper } from './src/main/ets/hihttp/protocol/HiProtocol';
export { HiHandshake } from './src/main/ets/hihttp/ssl/HiHandshake';
export { HiDns, HiDnsSystem, HiDnsBridge } from './src/main/ets/hihttp/connection/HiDns';
export { HiConnectionPool } from './src/main/ets/hihttp/connection/HiConnectionPool';

// Utils
export { HiSha256 } from './src/main/ets/hihttp/util/HiSha256';

export { HiProxy } from './src/main/ets/hihttp/connection/HiProxy';
export { HiCertificatePinner, HiCertificatePinnerBuilder } from './src/main/ets/hihttp/ssl/HiCertificatePinner';
export { HiUploadSource, HiStreamingRequestBody } from './src/main/ets/hihttp/request/HiStreamingRequestBody';
export { HiTlsPolicy } from './src/main/ets/hihttp/ssl/HiTlsPolicy';
export { fileRequestBody } from './src/main/ets/hihttp/request/HiFileUpload';
export { HiDownloadCall, HiDownloadDestination, HiDownloadTarget, HiDownloadResult } from './src/main/ets/hihttp/response/HiDownload';
