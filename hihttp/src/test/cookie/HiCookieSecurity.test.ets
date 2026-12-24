import { describe, it, expect } from '@ohos/hypium';
import { HiCookie } from '../../main/ets/hihttp/cookie/HiCookie';
import { HiCookieParser } from '../../main/ets/hihttp/cookie/HiCookieParser';
import { HiDefaultCookieJar } from '../../main/ets/hihttp/cookie/HiDefaultCookieJar';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

// RFC 6265 安全行为：跨域 Domain 注入拒绝、Max-Age/Expires 优先级
export default function hiCookieSecurityTest() {
  describe('HiCookieParser domain security', () => {
    it('cross_domain_attribute_rejected', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('a=1; Domain=evil.com', url);
      expect(cookie === undefined).assertTrue();
    });

    it('sibling_domain_attribute_rejected', 0, () => {
      const url: HiUrl = HiUrl.parse('https://login.bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('a=1; Domain=other-bank.com', url);
      expect(cookie === undefined).assertTrue();
    });

    it('own_domain_attribute_accepted', 0, () => {
      const url: HiUrl = HiUrl.parse('https://login.bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('a=1; Domain=bank.com', url);
      expect(cookie !== undefined).assertTrue();
      expect(cookie !== undefined && cookie.domain).assertEqual('bank.com');
      expect(cookie !== undefined && cookie.matches(HiUrl.parse('https://sub.bank.com/'))).assertTrue();
      expect(cookie !== undefined && cookie.hostOnly).assertFalse();
    });

    it('exact_host_domain_attribute_accepted', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('a=1; Domain=bank.com', url);
      expect(cookie !== undefined).assertTrue();
    });

    it('no_domain_attribute_host_only', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('a=1', url);
      expect(cookie !== undefined && cookie.hostOnly).assertTrue();
      expect(cookie !== undefined && cookie.domain).assertEqual('bank.com');
      expect(cookie !== undefined && cookie.matches(HiUrl.parse('https://sub.bank.com/'))).assertFalse();
    });

    it('secure_prefix_requires_https', 0, () => {
      const httpUrl: HiUrl = HiUrl.parse('http://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('__Secure-a=1; Secure', httpUrl);
      expect(cookie === undefined).assertTrue();
    });

    it('secure_prefix_without_secure_flag_rejected', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('__Secure-a=1', url);
      expect(cookie === undefined).assertTrue();
    });

    it('host_prefix_valid_accepted', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('__Host-a=1; Secure', url);
      expect(cookie !== undefined).assertTrue();
      expect(cookie !== undefined && cookie.hostOnly).assertTrue();
      expect(cookie !== undefined && cookie.path).assertEqual('/');
    });

    it('host_prefix_with_domain_rejected', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('__Host-a=1; Secure; Domain=bank.com', url);
      expect(cookie === undefined).assertTrue();
    });
  });

  describe('HiCookieParser expiry precedence', () => {
    it('max_age_wins_over_expires', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const past: string = 'Wed, 21 Oct 2015 07:28:00 GMT';
      const before: number = Date.now();
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader(
        'a=1; Expires=' + past + '; Max-Age=3600', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        // Max-Age 优先：过期时间应为 now + 3600s，而非已过去的 Expires
        expect(cookie.expiresAt > before + 3000 * 1000).assertTrue();
        expect(cookie.persistent).assertTrue();
      }
    });

    it('max_age_wins_regardless_of_order', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const past: string = 'Wed, 21 Oct 2015 07:28:00 GMT';
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader(
        'a=1; Max-Age=3600; Expires=' + past, url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.expiresAt > Date.now() + 3000 * 1000).assertTrue();
      }
    });

    it('max_age_zero_expires_immediately', 0, () => {
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const cookie: HiCookie | undefined =
        HiCookieParser.parseSetCookieHeader('a=1; Max-Age=0', url);
      expect(cookie !== undefined && cookie.expiresAt).assertEqual(-Math.pow(2, 63));
    });
  });

  describe('HiDefaultCookieJar save-side defense', () => {
    it('foreign_domain_cookie_rejected_on_save', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const forged: HiCookie = HiCookie.builder()
        .name('sid').value('x').domain('evil.com').hostOnly(false).build();
      jar.saveFromResponse(url, [forged]);
      expect(jar.getAllCookies().length).assertEqual(0);
    });

    it('matching_domain_cookie_saved', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://bank.com/');
      const ok: HiCookie = HiCookie.builder()
        .name('sid').value('x').domain('bank.com').hostOnly(false).build();
      jar.saveFromResponse(url, [ok]);
      expect(jar.getAllCookies().length).assertEqual(1);
    });

    it('host_only_mismatch_rejected_on_save', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://evil.com/');
      const forged: HiCookie = HiCookie.builder()
        .name('sid').value('x').domain('bank.com').hostOnly(true).build();
      jar.saveFromResponse(url, [forged]);
      expect(jar.getAllCookies().length).assertEqual(0);
    });

    it('forged_cookie_not_sent_to_foreign_host', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const bankUrl: HiUrl = HiUrl.parse('https://bank.com/');
      const forged: HiCookie = HiCookie.builder()
        .name('sid').value('x').domain('evil.com').hostOnly(false).build();
      jar.saveFromResponse(bankUrl, [forged]);
      const evilUrl: HiUrl = HiUrl.parse('https://evil.com/');
      expect(jar.loadForRequest(evilUrl).length).assertEqual(0);
    });
  });
}
