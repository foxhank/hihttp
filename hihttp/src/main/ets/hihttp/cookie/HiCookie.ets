import { asciiHostname } from '../url/HiIdna';
import { canonicalIpv6 } from '../url/HiIpv6';
import { HiSameSite } from './HiSameSite';
import { HiCookieDomainMatcher } from './HiCookieDomainMatcher';
import { HiCookieParser } from './HiCookieParser';
import { HiCookiePathMatcher } from './HiCookiePathMatcher';
import { HiUrl } from '../url/HiUrl';
import { HiHeaders } from '../headers/HiHeaders';

export class HiCookie {
  readonly name: string = '';
  readonly value: string = '';
  readonly expiresAt: number = 253402300799999;
  readonly domain: string = '';
  readonly path: string = '/';
  readonly secure: boolean = false;
  readonly httpOnly: boolean = false;
  readonly hostOnly: boolean = false;
  readonly persistent: boolean = false;
  readonly sameSite: HiSameSite = HiSameSite.UNSPECIFIED;
  readonly partitionKey: string = '';
  readonly creationTime: number = 0;
  readonly lastAccessTime: number = 0;

  constructor(
    name: string, value: string, expiresAt: number, domain: string, path: string,
    secure: boolean, httpOnly: boolean, hostOnly: boolean, persistent: boolean,
    sameSite: HiSameSite, partitionKey: string, creationTime: number, lastAccessTime: number
  ) {
    this.name = name;
    this.value = value;
    this.expiresAt = expiresAt;
    this.domain = domain;
    this.path = path;
    this.secure = secure;
    this.httpOnly = httpOnly;
    this.hostOnly = hostOnly;
    this.persistent = persistent;
    this.sameSite = sameSite;
    this.partitionKey = partitionKey;
    this.creationTime = creationTime;
    this.lastAccessTime = lastAccessTime;
  }

  static builder(): HiCookieBuilder {
    return new HiCookieBuilder();
  }

  withExpiresAt(expiresAt: number): HiCookie {
    return new HiCookie(
      this.name, this.value, expiresAt, this.domain, this.path,
      this.secure, this.httpOnly, this.hostOnly, this.persistent,
      this.sameSite, this.partitionKey, this.creationTime, this.lastAccessTime
    );
  }

  newBuilder(): HiCookieBuilder {
    return HiCookie.builder().name(this.name).value(this.value).expiresAt(this.expiresAt)
      .domain(this.domain).hostOnly(this.hostOnly).path(this.path).secure(this.secure).httpOnly(this.httpOnly)
      .persistent(this.persistent).sameSite(this.sameSite).partitionKey(this.partitionKey)
      .creationTime(this.creationTime).lastAccessTime(this.lastAccessTime);
  }

  withValue(value: string): HiCookie {
    return new HiCookie(
      this.name, value, this.expiresAt, this.domain, this.path,
      this.secure, this.httpOnly, this.hostOnly, this.persistent,
      this.sameSite, this.partitionKey, this.creationTime, this.lastAccessTime
    );
  }

  withLastAccessTime(lastAccessTime: number): HiCookie {
    return new HiCookie(
      this.name, this.value, this.expiresAt, this.domain, this.path,
      this.secure, this.httpOnly, this.hostOnly, this.persistent,
      this.sameSite, this.partitionKey, this.creationTime, lastAccessTime
    );
  }

  isExpiredAt(time: number): boolean {
    return time >= this.expiresAt;
  }

  // OkHttp 语义：域匹配（host-only 或 domain-match）、路径匹配、Secure 传输限制一并判定
  matches(url: HiUrl): boolean {
    if (this.secure && !url.isHttps) {
      return false;
    }
    if (this.hostOnly) {
      if (url.host !== this.domain) {
        return false;
      }
    } else {
      if (!HiCookieDomainMatcher.domainMatches(this.domain, url.host)) {
        return false;
      }
    }
    return HiCookiePathMatcher.matches(this.path, url.encodedPath);
  }

  toString(): string {
    let result: string = this.name + '=' + this.value;
    if (this.persistent) {
      result += this.expiresAt === -Math.pow(2, 63) ? '; max-age=0' : '; expires=' + new Date(this.expiresAt).toUTCString();
    }
    if (!this.hostOnly && this.domain.length > 0) {
      result += '; domain=' + this.domain;
    }
    if (this.path.length > 0) {
      result += '; path=' + this.path;
    }
    if (this.secure) {
      result += '; secure';
    }
    if (this.httpOnly) {
      result += '; httponly';
    }
    if (this.sameSite !== HiSameSite.UNSPECIFIED) {
      result += '; samesite=' + this.sameSite;
    }
    return result;
  }

  equals(other: HiCookie): boolean {
    return this.name === other.name && this.domain === other.domain && this.path === other.path &&
      this.value === other.value && this.expiresAt === other.expiresAt && this.secure === other.secure &&
      this.httpOnly === other.httpOnly && this.persistent === other.persistent &&
      this.hostOnly === other.hostOnly && this.sameSite === other.sameSite;
  }

  hashCode(): number {
    let h: number = 17;
    const timeHash: number = (this.expiresAt | 0) ^ (Math.floor(this.expiresAt / 4294967296) | 0);
    const fields: number[] = [this.strHash(this.name), this.strHash(this.value), timeHash,
      this.strHash(this.domain), this.strHash(this.path), this.secure ? 1231 : 1237, this.httpOnly ? 1231 : 1237,
      this.persistent ? 1231 : 1237, this.hostOnly ? 1231 : 1237, this.strHash(this.sameSite)];
    for (const field of fields) { h = (31 * h + field) | 0; }
    return h;
  }

  private strHash(s: string): number {
    let h: number = 0;
    for (let i: number = 0; i < s.length; i++) {
      h = (31 * h + s.charCodeAt(i)) | 0;
    }
    return h;
  }

  // 统一入口：委托 HiCookieParser，避免两套 Set-Cookie 解析行为漂移
  static parse(url: HiUrl, setCookieHeader: string): HiCookie | undefined {
    return HiCookieParser.parseSetCookieHeader(setCookieHeader, url);
  }

  static parseAll(url: HiUrl, headers: HiHeaders): HiCookie[] {
    return HiCookieParser.parseSetCookieHeaders(headers.values('Set-Cookie'), url);
  }
}

export class HiCookieBuilder {
  private p_name: string | undefined = undefined;
  private p_value: string | undefined = undefined;
  private p_expiresAt: number = 253402300799999;
  private p_domain: string = '';
  private p_path: string = '/';
  private p_secure: boolean = false;
  private p_httpOnly: boolean = false;
  private p_hostOnly: boolean = false;
  private p_persistent: boolean = false;
  private p_sameSite: HiSameSite = HiSameSite.UNSPECIFIED;
  private p_partitionKey: string = '';
  private p_creationTime: number = 0;
  private p_lastAccessTime: number = 0;

  name(name: string): HiCookieBuilder {
    if (name.trim() !== name) { throw new Error('cookie name is not trimmed'); }
    this.p_name = name;
    return this;
  }

  value(value: string): HiCookieBuilder {
    if (value.trim() !== value) { throw new Error('cookie value is not trimmed'); }
    this.p_value = value;
    return this;
  }

  expiresAt(expiresAt: number): HiCookieBuilder {
    this.p_expiresAt = expiresAt <= 0 ? -Math.pow(2, 63) : Math.min(253402300799999, expiresAt);
    this.p_persistent = true;
    return this;
  }

  domain(domain: string): HiCookieBuilder {
    this.p_hostOnly = false;
    this.p_domain = domain.includes(':') ? canonicalIpv6(domain) : asciiHostname(domain);
    return this;
  }

  hostOnlyDomain(domain: string): HiCookieBuilder {
    return this.domain(domain).hostOnly(true);
  }

  path(path: string): HiCookieBuilder {
    if (!path.startsWith('/')) { throw new Error('path is not absolute'); }
    this.p_path = path;
    return this;
  }

  secure(secure: boolean): HiCookieBuilder {
    this.p_secure = secure;
    return this;
  }

  httpOnly(httpOnly: boolean): HiCookieBuilder {
    this.p_httpOnly = httpOnly;
    return this;
  }

  hostOnly(hostOnly: boolean): HiCookieBuilder {
    this.p_hostOnly = hostOnly;
    return this;
  }

  persistent(persistent: boolean): HiCookieBuilder {
    this.p_persistent = persistent;
    return this;
  }

  sameSite(sameSite: HiSameSite): HiCookieBuilder {
    this.p_sameSite = sameSite;
    return this;
  }

  partitionKey(partitionKey: string): HiCookieBuilder {
    this.p_partitionKey = partitionKey;
    return this;
  }

  creationTime(creationTime: number): HiCookieBuilder {
    this.p_creationTime = creationTime;
    return this;
  }

  lastAccessTime(lastAccessTime: number): HiCookieBuilder {
    this.p_lastAccessTime = lastAccessTime;
    return this;
  }

  build(): HiCookie {
    if (this.p_name === undefined || this.p_value === undefined || this.p_domain.length === 0) {
      throw new Error('cookie name, value and domain are required');
    }
    return new HiCookie(
      this.p_name, this.p_value, this.p_expiresAt, this.p_domain, this.p_path,
      this.p_secure, this.p_httpOnly, this.p_hostOnly, this.p_persistent,
      this.p_sameSite, this.p_partitionKey, this.p_creationTime, this.p_lastAccessTime
    );
  }
}
