// 移植自 OkHttp HeadersTest.kt 与 CookieTest.kt：沿用原测试名与期望值。
// 偏差说明：HiHeaders 存储时对名称做小写规范化（HTTP 语义等价），因此 name(i) 输出为小写。
import { describe, it, expect } from '@ohos/hypium';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiCookie } from '../../main/ets/hihttp/cookie/HiCookie';
import { HiCookieParser } from '../../main/ets/hihttp/cookie/HiCookieParser';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

export default function headersCookieOkHttpTest() {
  describe('Headers (ported from OkHttp HeadersTest)', () => {
    it('ofTrimsValue', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['a', ' value ']);
      expect(headers.get('a')).assertEqual('value');
    });

    it('getReturnsLastValue', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['a', '1', 'a', '2']);
      expect(headers.get('a')).assertEqual('2');
    });

    it('valuesReturnsAllOccurrences', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['a', '1', 'b', '2', 'a', '3']);
      const values: string[] = headers.values('a');
      expect(values.length).assertEqual(2);
      expect(values[0]).assertEqual('1');
      expect(values[1]).assertEqual('3');
    });

    it('getIsCaseInsensitive', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['Cache-Control', 'no-cache']);
      expect(headers.get('cache-control')).assertEqual('no-cache');
      expect(headers.get('CACHE-CONTROL')).assertEqual('no-cache');
    });

    it('addLenientValuesAreVisibleToLookup', 0, () => {
      const builder: HiHeadersBuilder = new HiHeadersBuilder();
      builder.addLenient('Mixed-Case', 'value');
      const headers: HiHeaders = builder.build();
      expect(headers.get('mixed-case')).assertEqual('value');
      expect(headers.get('MIXED-CASE')).assertEqual('value');
    });

    it('sizeCountsPairs', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['a', '1', 'b', '2']);
      expect(headers.size).assertEqual(2);
    });

    it('nameAndValueByIndex', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['a', '1', 'b', '2']);
      expect(headers.name(0)).assertEqual('a');
      expect(headers.value(0)).assertEqual('1');
      expect(headers.name(1)).assertEqual('b');
      expect(headers.value(1)).assertEqual('2');
    });

    it('builderSetReplacesAllInstances', 0, () => {
      const builder: HiHeadersBuilder = new HiHeadersBuilder();
      builder.add('a', '1');
      builder.add('a', '2');
      builder.set('a', '3');
      const headers: HiHeaders = builder.build();
      expect(headers.values('a').length).assertEqual(1);
      expect(headers.get('a')).assertEqual('3');
    });

    it('builderRemoveAllRemovesEveryInstance', 0, () => {
      const builder: HiHeadersBuilder = new HiHeadersBuilder();
      builder.add('a', '1');
      builder.add('A', '2');
      builder.removeAll('a');
      expect(builder.build().size).assertEqual(0);
    });
  });

  describe('Cookie (ported from OkHttp CookieTest)', () => {
    it('noDomainIsHostOnly', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(HiUrl.parse('http://example.com/foo'), 'a=1');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.domain).assertEqual('example.com');
        expect(cookie.hostOnly).assertTrue();
      }
    });

    it('domainMatch', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/foo');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'a=1; Domain=example.com');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.matches(HiUrl.parse('https://example.com/bar'))).assertTrue();
        expect(cookie.matches(HiUrl.parse('https://www.example.com/bar'))).assertTrue();
        expect(cookie.hostOnly).assertFalse();
      }
    });

    it('domainMatchButSubdomain', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/foo'), 'a=1; Domain=example.com');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.matches(HiUrl.parse('https://sub.example.com/'))).assertTrue();
      }
    });

    it('domainDoesNotMatchSuffix', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/foo'), 'a=1; Domain=example.com');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.matches(HiUrl.parse('https://notexample.com/'))).assertFalse();
      }
    });

    it('caseInsensitiveDomainMatch', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/foo'), 'a=1; Domain=EXAMPLE.COM');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.matches(HiUrl.parse('https://example.com/'))).assertTrue();
      }
    });

    it('defaultPathIsDirectoryOfRequestPath', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/foo/bar'), 'a=1');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.path).assertEqual('/foo');
      }
    });

    it('pathMatchExact', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/foo/bar'), 'a=1; Path=/foo/bar');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.matches(HiUrl.parse('https://example.com/foo/bar'))).assertTrue();
        expect(cookie.matches(HiUrl.parse('https://example.com/foo/bar/'))).assertTrue();
        expect(cookie.matches(HiUrl.parse('https://example.com/foo/bar/baz'))).assertTrue();
      }
    });

    it('pathDoesNotMatchPartialSegment', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/foo/bar'), 'a=1; Path=/foo/bar');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.matches(HiUrl.parse('https://example.com/foo/barbar'))).assertFalse();
      }
    });

    it('secureCookiesNotSentOverHttp', 0, () => {
      const httpsCookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/'), 'a=1; Secure');
      expect(httpsCookie !== undefined).assertTrue();
      if (httpsCookie !== undefined) {
        expect(httpsCookie.matches(HiUrl.parse('https://example.com/'))).assertTrue();
        expect(httpsCookie.matches(HiUrl.parse('http://example.com/'))).assertFalse();
      }
    });

    it('expiresAtFromExpiresAttribute', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/'), 'a=1; Expires=Wed, 09 Jun 2021 10:18:14 GMT');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.expiresAt).assertEqual(1623233894000);
      }
    });

    it('maxAgeOverridesExpires', 0, () => {
      const cookie: HiCookie | undefined = HiCookie.parse(
        HiUrl.parse('https://example.com/'), 'a=1; Expires=Wed, 09 Jun 2021 10:18:14 GMT; Max-Age=60');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        // now(略) + 60s，远早于 2021 时间戳
        expect(cookie.expiresAt > Date.now()).assertTrue();
      }
    });

    it('parseAllCollectsEverySetCookie', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookies: HiCookie[] = HiCookieParser.parseSetCookieHeaders(['a=1', 'b=2'], url);
      expect(cookies.length).assertEqual(2);
      expect(cookies[0].name).assertEqual('a');
      expect(cookies[1].name).assertEqual('b');
    });
  });
}
