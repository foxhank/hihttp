import { HiDownloadCall, HiDownloadController, HiDownloadDestination } from '../response/HiDownload';
import { HiTlsPolicy } from '../ssl/HiTlsPolicy';
import { HiProxy } from '../connection/HiProxy';
import { HiCertificatePinner } from '../ssl/HiCertificatePinner';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCall, HiCallFactory, HiCallTimeout } from '../call/HiCall';
import { HiRealCall } from '../call/HiRealCall';
import { HiCallback } from '../call/HiCall';
import { HiDispatcher } from '../call/HiDispatcher';
import { HiInterceptor } from '../interceptor/HiInterceptor';
import { HiBridgeInterceptor } from '../interceptor/HiBridgeInterceptor';
import { HiRetryAndFollowUpInterceptor } from '../interceptor/HiRetryAndFollowUpInterceptor';
import { HiCacheInterceptor } from '../interceptor/HiCacheInterceptor';
import { HiCallServerInterceptor } from '../interceptor/HiCallServerInterceptor';
import { HiCacheStore } from '../cache/HiCacheStore';
import { HiCookieJar } from '../cookie/HiCookieJar';
import { HiAuthenticator } from '../auth/HiAuthenticator';
import { HiDefaultAuthenticator } from '../auth/HiAuthenticator';
import { HiWebSocket, HiWebSocketFactory } from '../websocket/HiWebSocket';
import { HiWebSocketListener } from '../websocket/HiWebSocket';
import { HiEventListenerFactory, HiNoOpEventListenerFactory } from '../event/HiEventListener';
import { HiConnectionPool } from '../connection/HiConnectionPool';
import { HiDns, HiDnsSystem, HiDnsBridge } from '../connection/HiDns';
import { rcp } from '@kit.RemoteCommunicationKit';

export class HiHttpClient implements HiCallFactory, HiWebSocketFactory {
  private readonly interceptors: HiInterceptor[];
  private readonly networkInterceptors: HiInterceptor[];
  private readonly cache: HiCacheStore | undefined;
  private readonly cookieJar: HiCookieJar | undefined;
  private readonly authenticator: HiAuthenticator;
  private readonly dispatcher: HiDispatcher;
  private readonly session: rcp.Session;
  private readonly connectTimeout: number;
  private readonly readTimeout: number;
  private readonly writeTimeout: number;
  private readonly followRedirects: boolean;
  private readonly followSslRedirects: boolean;
  private readonly eventListenerFactory: HiEventListenerFactory;
  private readonly connectionPool: HiConnectionPool;
  private readonly dns: HiDns | HiDnsSystem;

  readonly proxy: HiProxy;
  readonly tlsPolicy: HiTlsPolicy | undefined;
  readonly certificatePinner: HiCertificatePinner;
  private readonly retryOnConnectionFailure: boolean;
  private readonly callTimeout: number;

  constructor(builder: HiHttpClientBuilder = new HiHttpClientBuilder()) {
    this.tlsPolicy = builder.getTlsPolicy();
    this.proxy = builder.getProxy();
    this.certificatePinner = builder.getCertificatePinner();
    this.interceptors = builder.getInterceptorsList().slice();
    this.networkInterceptors = builder.getNetworkInterceptorsList().slice();
    this.cache = builder.getCacheValue();
    this.cookieJar = builder.getCookieJarValue();
    this.authenticator = builder.getAuthenticatorValue();
    this.dispatcher = builder.getDispatcherValue();
    this.connectTimeout = builder.getConnectTimeoutValue();
    this.readTimeout = builder.getReadTimeoutValue();
    this.writeTimeout = builder.getWriteTimeoutValue();
    this.retryOnConnectionFailure = builder.getRetryOnConnectionFailureValue();
    this.callTimeout = builder.getCallTimeoutValue();
    this.followRedirects = builder.getFollowRedirectsValue();
    this.followSslRedirects = builder.getFollowSslRedirectsValue();
    this.eventListenerFactory = builder.getEventListenerFactoryValue();
    this.connectionPool = builder.getConnectionPoolValue();
    this.dns = builder.getDnsValue();

    // 重定向由 HiRetryAndFollowUpInterceptor 独占管理，rcp 层一律关闭自动跟随，
    // 这样 followRedirects/followSslRedirects 语义才可控
    const transfer: rcp.TransferConfiguration = { autoRedirect: false };
    if (this.connectTimeout > 0 || this.readTimeout > 0) {
      const timeout: rcp.Timeout = {};
      if (this.connectTimeout > 0) {
        timeout.connectMs = this.connectTimeout * 1000;
      }
      if (this.readTimeout > 0) {
        timeout.transferMs = this.readTimeout * 1000;
      }
      transfer.timeout = timeout;
    }
    const requestConfiguration: rcp.Configuration = {
      transfer: transfer, proxy: this.proxy.toRcp()
    };
    if (!(this.dns instanceof HiDnsSystem)) {
      // 自定义 DNS 桥接为 rcp DynamicDnsRule，rcp 优先使用 lookup 返回的地址
      requestConfiguration.dns = HiDnsBridge.toRcpDnsConfiguration(this.dns);
    }
    const sessionConfig: rcp.SessionConfiguration = {
      requestConfiguration: requestConfiguration,
      connectionConfiguration: {
        maxConnectionsPerHost: this.connectionPool.maxConnectionsPerHost,
        maxTotalConnections: this.connectionPool.maxConnectionsTotal
      }
    };
    this.session = rcp.createSession(sessionConfig);
  }

  newBuilder(): HiHttpClientBuilder {
    const builder: HiHttpClientBuilder = new HiHttpClientBuilder();
    for (let i: number = 0; i < this.interceptors.length; i++) {
      builder.addInterceptor(this.interceptors[i]);
    }
    for (let i: number = 0; i < this.networkInterceptors.length; i++) {
      builder.addNetworkInterceptor(this.networkInterceptors[i]);
    }
    if (this.cache !== undefined) {
      builder.cache(this.cache);
    }
    if (this.cookieJar !== undefined) {
      builder.cookieJar(this.cookieJar);
    }
    builder.tlsPolicy(this.tlsPolicy);
    builder.proxy(this.proxy).certificatePinner(this.certificatePinner);
    builder.authenticator(this.authenticator);
    builder.dispatcher(this.dispatcher);
    builder.connectTimeout(this.connectTimeout);
    builder.readTimeout(this.readTimeout);
    builder.writeTimeout(this.writeTimeout);
    builder.retryOnConnectionFailure(this.retryOnConnectionFailure);
    builder.callTimeout(this.callTimeout);
    builder.followRedirects(this.followRedirects);
    builder.followSslRedirects(this.followSslRedirects);
    builder.eventListenerFactory(this.eventListenerFactory);
    builder.connectionPool(this.connectionPool);
    builder.dns(this.dns);
    return builder;
  }

  // 释放会话资源（创建的 session 应及时关闭）
  close(): void {
    this.session.close();
  }

  newCall(request: HiRequest): HiCall {
    return this.createCall(request);
  }

  newDownload(request: HiRequest, destination: HiDownloadDestination): HiDownloadCall {
    const controller: HiDownloadController = new HiDownloadController(destination);
    const downloadRequest: HiRequest = request.header('Accept-Encoding') === undefined ?
      request.newBuilder().header('Accept-Encoding', 'identity').build() : request;
    return new HiDownloadCall(this.createCall(downloadRequest, controller), controller);
  }

  private createCall(request: HiRequest, download?: HiDownloadController): HiCall {
    const fullInterceptors: HiInterceptor[] = this.getInterceptors(download);
    return new HiRealCall(request, fullInterceptors, this.createCallTimeout(), this.dispatcher, this.session, this.eventListenerFactory,
      fullInterceptors.length - this.networkInterceptors.length - 1);
  }

  enqueue(request: HiRequest, callback: HiCallback): void {
    this.newCall(request).enqueue(callback);
  }

  // builder 侧超时单位为秒，HiCallTimeout 内部统一持有毫秒
  private createCallTimeout(): HiCallTimeout {
    return new HiCallTimeout(
      this.callTimeout * 1000, this.readTimeout * 1000, this.writeTimeout * 1000, this.connectTimeout * 1000
    );
  }

  // source 支持 HiRequest（带自定义头/子协议）或 url 字符串
  newWebSocket(source: HiRequest | string, listener: HiWebSocketListener): HiWebSocket {
    if (this.certificatePinner.enabled || this.tlsPolicy !== undefined || this.proxy !== HiProxy.SYSTEM) {
      throw new Error('This WebSocket transport cannot enforce a custom HTTP proxy or certificate pins');
    }
    const ws: HiWebSocket = new HiWebSocket(source, listener);
    ws.connect();
    return ws;
  }

  getCache(): HiCacheStore | undefined {
    return this.cache;
  }

  getCookieJar(): HiCookieJar | undefined {
    return this.cookieJar;
  }

  getDispatcher(): HiDispatcher {
    return this.dispatcher;
  }

  getSession(): rcp.Session {
    return this.session;
  }

  getEventListenerFactory(): HiEventListenerFactory {
    return this.eventListenerFactory;
  }

  getConnectionPool(): HiConnectionPool {
    return this.connectionPool;
  }

  getDns(): HiDns | HiDnsSystem {
    return this.dns;
  }

  private getInterceptors(download?: HiDownloadController): HiInterceptor[] {
    const fullList: HiInterceptor[] = [];
    for (let i: number = 0; i < this.interceptors.length; i++) {
      fullList.push(this.interceptors[i]);
    }
    fullList.push(new HiRetryAndFollowUpInterceptor(this.followRedirects, this.followSslRedirects, this.authenticator, this.retryOnConnectionFailure, this.proxy.httpEndpoint));
    fullList.push(new HiBridgeInterceptor(this.cookieJar));
    fullList.push(new HiCacheInterceptor(download !== undefined || this.certificatePinner.enabled || this.tlsPolicy !== undefined ? undefined : this.cache));
    for (let i: number = 0; i < this.networkInterceptors.length; i++) {
      fullList.push(this.networkInterceptors[i]);
    }
    fullList.push(new HiCallServerInterceptor(this.session, this.proxy, this.certificatePinner, this.tlsPolicy, download));
    return fullList;
  }
}

export class HiHttpClientBuilder {
  private p_tlsPolicy: HiTlsPolicy | undefined = undefined;
  getTlsPolicy(): HiTlsPolicy | undefined { return this.p_tlsPolicy; }
  tlsPolicy(policy: HiTlsPolicy | undefined): HiHttpClientBuilder { this.p_tlsPolicy = policy; return this; }
  private p_proxy: HiProxy = HiProxy.SYSTEM;
  private p_pinner: HiCertificatePinner = new HiCertificatePinner();
  getProxy(): HiProxy { return this.p_proxy; }
  getCertificatePinner(): HiCertificatePinner { return this.p_pinner; }
  proxy(proxy: HiProxy): HiHttpClientBuilder { this.p_proxy = proxy; return this; }
  certificatePinner(pinner: HiCertificatePinner): HiHttpClientBuilder { this.p_pinner = pinner; return this; }

  private p_interceptors: HiInterceptor[] = [];
  private p_networkInterceptors: HiInterceptor[] = [];
  private p_cache: HiCacheStore | undefined = undefined;
  private p_cookieJar: HiCookieJar | undefined = undefined;
  private p_authenticator: HiAuthenticator = new HiDefaultAuthenticator();
  private p_dispatcher: HiDispatcher = new HiDispatcher();
  private p_connectTimeout: number = 10;
  private p_readTimeout: number = 10;
  private p_writeTimeout: number = 10;
  private p_retryOnConnectionFailure: boolean = true;
  private p_callTimeout: number = 0;
  private p_followRedirects: boolean = true;
  private p_followSslRedirects: boolean = true;
  private p_eventListenerFactory: HiEventListenerFactory = new HiNoOpEventListenerFactory();
  private p_connectionPool: HiConnectionPool = new HiConnectionPool();
  private p_dns: HiDns | HiDnsSystem = HiDnsSystem.INSTANCE;

  // 供 HiHttpClient 构造读取（ArkTS 类级私有，跨类需显式访问器）
  getInterceptorsList(): HiInterceptor[] { return this.p_interceptors; }
  getNetworkInterceptorsList(): HiInterceptor[] { return this.p_networkInterceptors; }
  getCacheValue(): HiCacheStore | undefined { return this.p_cache; }
  getCookieJarValue(): HiCookieJar | undefined { return this.p_cookieJar; }
  getAuthenticatorValue(): HiAuthenticator { return this.p_authenticator; }
  getDispatcherValue(): HiDispatcher { return this.p_dispatcher; }
  getConnectTimeoutValue(): number { return this.p_connectTimeout; }
  getReadTimeoutValue(): number { return this.p_readTimeout; }
  getWriteTimeoutValue(): number { return this.p_writeTimeout; }
  getRetryOnConnectionFailureValue(): boolean { return this.p_retryOnConnectionFailure; }
  getCallTimeoutValue(): number { return this.p_callTimeout; }
  getFollowRedirectsValue(): boolean { return this.p_followRedirects; }
  getFollowSslRedirectsValue(): boolean { return this.p_followSslRedirects; }
  getEventListenerFactoryValue(): HiEventListenerFactory { return this.p_eventListenerFactory; }
  getConnectionPoolValue(): HiConnectionPool { return this.p_connectionPool; }
  getDnsValue(): HiDns | HiDnsSystem { return this.p_dns; }

  addInterceptor(interceptor: HiInterceptor): HiHttpClientBuilder {
    this.p_interceptors.push(interceptor);
    return this;
  }

  addNetworkInterceptor(interceptor: HiInterceptor): HiHttpClientBuilder {
    this.p_networkInterceptors.push(interceptor);
    return this;
  }

  cache(cache: HiCacheStore | undefined): HiHttpClientBuilder {
    this.p_cache = cache;
    return this;
  }

  cookieJar(cookieJar: HiCookieJar): HiHttpClientBuilder {
    this.p_cookieJar = cookieJar;
    return this;
  }

  authenticator(authenticator: HiAuthenticator): HiHttpClientBuilder {
    this.p_authenticator = authenticator;
    return this;
  }

  dispatcher(dispatcher: HiDispatcher): HiHttpClientBuilder {
    this.p_dispatcher = dispatcher;
    return this;
  }

  private static durationSeconds(seconds: number): number {
    const ms: number = Math.floor(seconds * 1000);
    if (!Number.isFinite(seconds) || seconds < 0 || ms > 2147483647 || (seconds > 0 && ms === 0)) {
      throw new Error('timeout out of range');
    }
    return ms / 1000;
  }

  // 连接建立超时（单位：秒，0 表示不限）
  connectTimeout(timeout: number): HiHttpClientBuilder {
    this.p_connectTimeout = HiHttpClientBuilder.durationSeconds(timeout);
    return this;
  }

  // 传输读超时（单位：秒，0 表示不限）
  readTimeout(timeout: number): HiHttpClientBuilder {
    this.p_readTimeout = HiHttpClientBuilder.durationSeconds(timeout);
    return this;
  }

  // 预留：rcp 无 per-write 超时项，当前版本实际不生效（单位：秒）
  writeTimeout(timeout: number): HiHttpClientBuilder {
    this.p_writeTimeout = HiHttpClientBuilder.durationSeconds(timeout);
    return this;
  }

  // 单次调用整体超时（单位：秒，0 表示不限），到时先 cancel 底层传输再失败
  callTimeout(timeout: number): HiHttpClientBuilder {
    this.p_callTimeout = HiHttpClientBuilder.durationSeconds(timeout);
    return this;
  }

  retryOnConnectionFailure(retry: boolean): HiHttpClientBuilder {
    this.p_retryOnConnectionFailure = retry;
    return this;
  }

  followRedirects(follow: boolean): HiHttpClientBuilder {
    this.p_followRedirects = follow;
    return this;
  }

  followSslRedirects(follow: boolean): HiHttpClientBuilder {
    this.p_followSslRedirects = follow;
    return this;
  }

  eventListenerFactory(factory: HiEventListenerFactory): HiHttpClientBuilder {
    this.p_eventListenerFactory = factory;
    return this;
  }

  connectionPool(pool: HiConnectionPool): HiHttpClientBuilder {
    this.p_connectionPool = pool;
    return this;
  }

  dns(dns: HiDns | HiDnsSystem): HiHttpClientBuilder {
    this.p_dns = dns;
    return this;
  }

  build(): HiHttpClient {
    return new HiHttpClient(this);
  }
}
