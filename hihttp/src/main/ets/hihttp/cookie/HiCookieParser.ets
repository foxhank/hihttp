import { asciiHostname } from '../url/HiIdna';
import { canonicalIpv6 } from '../url/HiIpv6';
import { HiPublicSuffixList } from '../psl/HiPublicSuffixList';
import { HiCookie } from './HiCookie';
import { HiCookieBuilder } from './HiCookie';
import { HiCookieDateParser } from './HiCookieDateParser';
import { HiCookieDomainMatcher } from './HiCookieDomainMatcher';
import { HiCookiePathMatcher } from './HiCookiePathMatcher';
import { HiCookiePrefixValidator } from './HiCookiePrefixValidator';
import { HiSameSite } from './HiSameSite';
import { HiUrl } from '../url/HiUrl';

export class HiCookieParser {
  static parseSetCookieHeader(headerValue: string, url: HiUrl): HiCookie | undefined {
    const parts: string[] = HiCookieParser.splitParts(headerValue);
    if (parts.length === 0) {
      return undefined;
    }

    const nameValuePair: string[] = HiCookieParser.splitNameValue(parts[0]);
    // RFC 6265 5.2：首段缺 '=' 或名为空时整体忽略该 cookie
    if (parts[0].indexOf('=') === -1 || nameValuePair[0].length === 0 || /[^ -~]/.test(nameValuePair[0]) || /[^ -~]/.test(nameValuePair[1])) {
      return undefined;
    }

    const builder: HiCookieBuilder = HiCookie.builder();
    builder.name(nameValuePair[0]);
    builder.value(nameValuePair[1]);

    let selectedDomain: string | undefined = undefined;
    let hasPath: boolean = false;
    // RFC 6265 5.3：Max-Age 与 Expires 同时存在时 Max-Age 优先，与出现顺序无关
    let expiresAt: number = -1;
    let maxAgeExpiry: number = -1;

    for (let i: number = 1; i < parts.length; i++) {
      const attrParts: string[] = HiCookieParser.splitNameValue(parts[i]);
      const attrName: string = attrParts[0].toLowerCase();

      if (attrName === 'expires') {
        const expires: number = HiCookieDateParser.parse(attrParts[1]);
        if (expires !== -1) {
          expiresAt = expires;
        }
      } else if (attrName === 'max-age') {
        const maxAge: number | undefined = HiCookieParser.parseMaxAge(attrParts[1]);
        if (maxAge !== undefined) {
          maxAgeExpiry = maxAge <= 0 ? 0 : Math.min(253402300799999, Date.now() + maxAge * 1000);
        }
      } else if (attrName === 'domain') {
        if (attrParts[1].length > 0) {
          let domain: string = attrParts[1];
          if (domain.startsWith('.')) {
            domain = domain.substring(1);
          }
          if (!domain.endsWith('.') && domain.length > 0) {
            try {
              selectedDomain = domain.includes(':') ? canonicalIpv6(domain) : asciiHostname(domain);
            } catch {
              // Ignore only an invalid Domain attribute, retaining any preceding valid one.
            }
          }
        }
      } else if (attrName === 'path') {
        if (attrParts[1].startsWith('/')) {
          hasPath = true;
          builder.path(attrParts[1]);
        }
      } else if (attrName === 'secure') {
        builder.secure(true);
      } else if (attrName === 'httponly') {
        builder.httpOnly(true);
      } else if (attrName === 'samesite') {
        const ss: HiSameSite = HiCookieParser.parseSameSite(attrParts[1]);
        builder.sameSite(ss);
      } else if (attrName === 'partitioned') {
        builder.partitionKey(url.host);
      }
    }

    if (maxAgeExpiry !== -1) {
      builder.expiresAt(maxAgeExpiry);
    } else if (expiresAt !== -1) {
      builder.expiresAt(expiresAt);
    }

    if (selectedDomain === undefined) {
      builder.hostOnlyDomain(url.host);
    } else {
      if (!HiCookieDomainMatcher.domainMatches(selectedDomain, url.host) ||
        (selectedDomain !== url.host && HiPublicSuffixList.DEFAULT.isPublicSuffix(selectedDomain))) { return undefined; }
      builder.domain(selectedDomain);
    }

    if (!hasPath) {
      builder.path(HiCookiePathMatcher.defaultPath(url.encodedPath));
    }

    builder.creationTime(Date.now());
    builder.lastAccessTime(Date.now());

    const built: HiCookie = builder.build();
    const cookie: HiCookie = maxAgeExpiry === -1 && expiresAt !== -1 ? built.withExpiresAt(expiresAt) : built;
    // RFC 6265bis 4.1.3/5.4：__Secure-/__Host- 前缀在存储前校验，违规整体拒绝
    if (HiCookiePrefixValidator.shouldReject(cookie, url.host, url.isHttps)) {
      return undefined;
    }
    return cookie;
  }

  static parseSetCookieHeaders(headers: string[], url: HiUrl): HiCookie[] {
    const result: HiCookie[] = [];
    for (let i: number = 0; i < headers.length; i++) {
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader(headers[i], url);
      if (cookie !== undefined) {
        result.push(cookie);
      }
    }
    return result;
  }

  private static splitParts(header: string): string[] {
    const result: string[] = [];
    let current: string = '';
    let inQuoted: boolean = false;

    for (let i: number = 0; i < header.length; i++) {
      const c: string = header[i];
      if (c === '"') {
        inQuoted = !inQuoted;
        current += c;
      } else if (c === ';' && !inQuoted) {
        const trimmed: string = current.trim();
        if (trimmed.length > 0) {
          result.push(trimmed);
        }
        current = '';
      } else {
        current += c;
      }
    }

    const trimmed: string = current.trim();
    if (trimmed.length > 0) {
      result.push(trimmed);
    }
    return result;
  }

  private static splitNameValue(part: string): string[] {
    const eqIdx: number = part.indexOf('=');
    if (eqIdx === -1) {
      return [part.trim(), ''];
    }
    return [part.substring(0, eqIdx).trim(), part.substring(eqIdx + 1).trim()];
  }

  private static parseMaxAge(value: string): number | undefined {
    return /^-?[0-9]+$/.test(value) ? Number(value) : undefined;
  }

  private static parseSameSite(value: string): HiSameSite {
    const lower: string = value.toLowerCase();
    if (lower === 'strict') {
      return HiSameSite.STRICT;
    }
    if (lower === 'lax') {
      return HiSameSite.LAX;
    }
    if (lower === 'none') {
      return HiSameSite.NONE;
    }
    return HiSameSite.UNSPECIFIED;
  }
}
