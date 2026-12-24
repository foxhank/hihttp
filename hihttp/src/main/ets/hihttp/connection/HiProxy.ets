import { rcp } from '@kit.RemoteCommunicationKit';
import { HiUrl } from '../url/HiUrl';

// Credentials are conveyed only through RCP's proxy security context, never as an origin header.
export class HiProxy {
  static readonly SYSTEM: HiProxy = new HiProxy('system');
  static readonly DIRECT: HiProxy = new HiProxy('no-proxy');
  private readonly mode: string;
  private readonly endpoint: string;
  private readonly username?: string;
  private readonly password?: string;
  private constructor(mode: string, endpoint: string = '',
    username?: string, password?: string) {
    this.mode = mode;
    this.endpoint = endpoint;
    this.username = username;
    this.password = password;
  }

  static http(host: string, port: number): HiProxy {
    if (!Number.isInteger(port) || port < 1 || port > 65535) { throw new Error('Invalid proxy port'); }
    const url = HiUrl.builder().scheme('http').host(host).port(port).build();
    const authority = url.host.includes(':') ? '[' + url.host + ']' : url.host;
    return new HiProxy('http', 'http://' + authority + ':' + port);
  }

  withBasicCredentials(username: string, password: string): HiProxy {
    if (this.mode !== 'http' || username.includes(':')) { throw new Error('Invalid HTTP proxy credentials'); }
    return new HiProxy(this.mode, this.endpoint, username, password);
  }

  toRcp(): rcp.ProxyConfiguration {
    if (this.mode === 'system') { return 'system'; }
    if (this.mode === 'no-proxy') { return 'no-proxy'; }
    const proxy: rcp.WebProxy = { url: this.endpoint, createTunnel: 'auto' };
    if (this.username !== undefined && this.password !== undefined) {
      proxy.security = { serverAuthentication: {
        authenticationType: 'basic', credential: { username: this.username, password: this.password }
      } };
    }
    return proxy;
  }

  get httpEndpoint(): string { return this.endpoint; }
}
