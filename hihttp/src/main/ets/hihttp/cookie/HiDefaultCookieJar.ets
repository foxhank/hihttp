import { HiUrl } from '../url/HiUrl';
import { HiCookie } from './HiCookie';
import { HiCookieJar } from './HiCookieJar';
import { HiCookieDomainMatcher } from './HiCookieDomainMatcher';
import { HiCookiePathMatcher } from './HiCookiePathMatcher';
import { HiCookiePrefixValidator } from './HiCookiePrefixValidator';
import { HiPublicSuffixList } from '../psl/HiPublicSuffixList';

export class HiDefaultCookieJar implements HiCookieJar {
  protected cookies: HiCookie[] = [];

  saveFromResponse(url: HiUrl, cookies: HiCookie[]): void {
    const host: string = url.host.toLowerCase();
    for (let i: number = 0; i < cookies.length; i++) {
      const cookie: HiCookie = cookies[i];
      // 纵深防御：解析器已拒绝 Domain 不匹配的 cookie，这里对
      // 手工构造/反序列化来源的 cookie 再校验一次（RFC 6265 5.3 第 6 步）
      if (cookie.hostOnly) {
        if (cookie.domain.toLowerCase() !== host) {
          continue;
        }
      } else if (!HiCookieDomainMatcher.domainMatches(cookie.domain, host)) {
        continue;
      }
      // RFC 6265 5.3：Domain 为公共后缀且不等于当前主机时拒绝该 cookie
      const effective: string = HiCookieDomainMatcher.effectiveDomain(cookie.domain);
      if (HiPublicSuffixList.DEFAULT.isPublicSuffix(effective) && effective !== host) {
        continue;
      }
      this.saveCookieInternal(cookie);
    }
    this.onCookiesChanged();
  }

  loadForRequest(url: HiUrl): HiCookie[] {
    return this.filterForRequest(url);
  }

  getAllCookies(): HiCookie[] {
    return this.cookies.slice();
  }

  reset(): void {
    this.cookies = [];
    this.onCookiesChanged();
  }

  protected saveCookieInternal(cookie: HiCookie): void {
    const updated: HiCookie[] = [];
    let replaced: boolean = false;
    for (let i: number = 0; i < this.cookies.length; i++) {
      if (this.cookies[i].name === cookie.name && this.cookies[i].domain === cookie.domain && this.cookies[i].path === cookie.path) {
        updated.push(cookie);
        replaced = true;
      } else {
        updated.push(this.cookies[i]);
      }
    }
    if (!replaced) {
      updated.push(cookie);
    }
    this.cookies = updated;
  }

  protected filterForRequest(url: HiUrl): HiCookie[] {
    const now: number = Date.now();
    const result: HiCookie[] = [];
    const kept: HiCookie[] = [];
    const secure: boolean = url.isHttps;

    for (let i: number = 0; i < this.cookies.length; i++) {
      const cookie: HiCookie = this.cookies[i];
      if (cookie.isExpiredAt(now)) {
        continue;
      }
      if (this.matchesRequest(cookie, url, secure)) {
        result.push(cookie);
      }
      kept.push(cookie);
    }
    this.cookies = kept;

    this.updateLastAccessTime(result, now);
    return result;
  }

  private matchesRequest(cookie: HiCookie, url: HiUrl, secure: boolean): boolean {
    if (HiCookiePrefixValidator.shouldReject(cookie, url.host, secure)) {
      return false;
    }
    if (cookie.hostOnly) {
      if (url.host !== cookie.domain) {
        return false;
      }
    } else {
      if (!HiCookieDomainMatcher.domainMatches(cookie.domain, url.host)) {
        return false;
      }
    }
    if (!HiCookiePathMatcher.matches(cookie.path, url.encodedPath)) {
      return false;
    }
    if (cookie.secure && !secure) {
      return false;
    }
    return true;
  }

  protected updateLastAccessTime(matched: HiCookie[], now: number): void {
    const updated: HiCookie[] = [];
    for (let i: number = 0; i < this.cookies.length; i++) {
      let cookie: HiCookie = this.cookies[i];
      for (let j: number = 0; j < matched.length; j++) {
        if (cookie.equals(matched[j])) {
          cookie = cookie.withLastAccessTime(now);
          break;
        }
      }
      updated.push(cookie);
    }
    this.cookies = updated;
  }

  protected onCookiesChanged(): void {
  }
}
