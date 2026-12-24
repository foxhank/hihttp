import { HiCookie } from './HiCookie';

// RFC 6265bis 4.1.3：__Secure-/__Host- 前缀约束。
// secure 参数为传输是否为 https；同时要求 cookie 自身带 Secure 属性
export class HiCookiePrefixValidator {
  static validate(cookie: HiCookie, url: string, secure: boolean): HiCookie | undefined {
    if (HiCookiePrefixValidator.shouldReject(cookie, url, secure)) {
      return undefined;
    }
    return cookie;
  }

  static shouldReject(cookie: HiCookie, url: string, secure: boolean): boolean {
    if (cookie.name.startsWith('__Secure-')) {
      if (!cookie.secure || !secure) {
        return true;
      }
    }
    if (cookie.name.startsWith('__Host-')) {
      if (!cookie.secure || !secure) {
        return true;
      }
      if (!cookie.hostOnly) {
        return true;
      }
      if (cookie.path !== '/') {
        return true;
      }
    }
    return false;
  }
}
