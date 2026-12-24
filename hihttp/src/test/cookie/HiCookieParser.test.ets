import { describe, it, expect } from '@ohos/hypium';
import { HiCookieParser } from '../../main/ets/hihttp/cookie/HiCookieParser';
import { HiCookie } from '../../main/ets/hihttp/cookie/HiCookie';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

export default function hiCookieParserTest() {
  describe('HiCookieParser', () => {
    it('parseSetCookieHeader_basic', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('sid=abc123', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.name).assertEqual('sid');
        expect(cookie.value).assertEqual('abc123');
        expect(cookie.domain).assertEqual('example.com');
      }
    });

    it('parseSetCookieHeader_withDomain', 0, () => {
      const url: HiUrl = HiUrl.parse('https://www.example.com/path');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('id=xyz; domain=example.com', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.domain).assertEqual('example.com');
        expect(cookie.hostOnly).assertFalse();
      }
    });

    it('parseSetCookieHeader_withPath', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a/b');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('token=val; path=/app', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.path).assertEqual('/app');
      }
    });

    it('parseSetCookieHeader_secure', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('sid=abc; secure', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.secure).assertTrue();
      }
    });

    it('parseSetCookieHeader_httpOnly', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('sid=abc; httponly', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.httpOnly).assertTrue();
      }
    });

    it('parseSetCookieHeader_maxAge', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('sid=abc; max-age=3600', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.persistent).assertTrue();
        expect(cookie.expiresAt > Date.now()).assertTrue();
      }
    });

    it('parseSetCookieHeader_sameSite', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('sid=abc; samesite=strict', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.sameSite).assertEqual('Strict');
      }
    });

    it('parseSetCookieHeader_emptyName_returns_undefined', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('=abc', url);
      expect(cookie).assertEqual(undefined);
    });

    it('parseSetCookieHeaders_multi', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookies: HiCookie[] = HiCookieParser.parseSetCookieHeaders(
        ['sid=abc', 'token=xyz'], url
      );
      expect(cookies.length).assertEqual(2);
      expect(cookies[0].name).assertEqual('sid');
      expect(cookies[1].name).assertEqual('token');
    });

    it('parseSetCookieHeader_domainLeadingDot', 0, () => {
      const url: HiUrl = HiUrl.parse('https://www.example.com/');
      const cookie: HiCookie | undefined = HiCookieParser.parseSetCookieHeader('id=val; domain=.example.com', url);
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.domain).assertEqual('example.com');
      }
    });
  });
}
