import { describe, it, expect } from '@ohos/hypium';
import { HiCookie } from '../../main/ets/hihttp/cookie/HiCookie';
import { HiCookieBuilder } from '../../main/ets/hihttp/cookie/HiCookie';
import { HiSameSite } from '../../main/ets/hihttp/cookie/HiSameSite';
import { HiCookieSerializer } from '../../main/ets/hihttp/cookie/HiCookieSerializer';
import { HiCookiePrefixValidator } from '../../main/ets/hihttp/cookie/HiCookiePrefixValidator';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

export default function hiCookieTest() {
  describe('HiCookie', () => {
    it('negative_max_age_deletes_cookie', 0, () => {
      const url = HiUrl.parse('https://example.org/docs/index');
      const cookie = HiCookie.parse(url, 'k=v; Max-Age=-1; Path=docs');
      expect(cookie?.persistent).assertEqual(true);
      expect(cookie?.isExpiredAt(Date.now())).assertEqual(true);
      expect(cookie?.path).assertEqual('/docs');
    });
    it('builder_basic', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('sid')
        .value('abc123')
        .domain('example.com')
        .path('/')
        .build();
      expect(cookie.name).assertEqual('sid');
      expect(cookie.value).assertEqual('abc123');
      expect(cookie.domain).assertEqual('example.com');
      expect(cookie.path).assertEqual('/');
    });

    it('builder_allFields', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('token')
        .value('xyz')
        .expiresAt(1000000)
        .domain('example.com')
        .path('/app')
        .secure(true)
        .httpOnly(true)
        .hostOnly(true)
        .sameSite(HiSameSite.LAX)
        .build();
      expect(cookie.name).assertEqual('token');
      expect(cookie.secure).assertTrue();
      expect(cookie.httpOnly).assertTrue();
      expect(cookie.hostOnly).assertTrue();
      expect(cookie.persistent).assertTrue();
      expect(cookie.sameSite).assertEqual(HiSameSite.LAX);
    });

    it('isExpiredAt_expired', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('a')
        .value('b')
        .expiresAt(1000)
        .domain('example.org').build();
      expect(cookie.isExpiredAt(2000)).assertTrue();
    });

    it('isExpiredAt_notExpired', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('a')
        .value('b')
        .expiresAt(10000)
        .domain('example.org').build();
      expect(cookie.isExpiredAt(5000)).assertFalse();
    });

    it('equals_distinguishes_value', 0, () => {
      const a: HiCookie = HiCookie.builder().name('x').value('1').domain('a.com').path('/').build();
      const b: HiCookie = HiCookie.builder().name('x').value('2').domain('a.com').path('/').build();
      expect(a.equals(b)).assertFalse();
      expect(a.equals(a.newBuilder().build())).assertTrue();
    });

    it('equals_diffName', 0, () => {
      const a: HiCookie = HiCookie.builder().name('x').value('1').domain('a.com').path('/').build();
      const b: HiCookie = HiCookie.builder().name('y').value('1').domain('a.com').path('/').build();
      expect(a.equals(b)).assertFalse();
    });

    it('hashCode_includes_value', 0, () => {
      const a: HiCookie = HiCookie.builder().name('x').value('1').domain('a.com').path('/').build();
      const b: HiCookie = HiCookie.builder().name('x').value('2').domain('a.com').path('/').build();
      expect(a.hashCode() !== b.hashCode()).assertTrue();
      expect(a.hashCode()).assertEqual(a.newBuilder().build().hashCode());
    });

    it('hashCode_diffIdentity', 0, () => {
      const a: HiCookie = HiCookie.builder().name('x').value('1').domain('a.com').path('/').build();
      const b: HiCookie = HiCookie.builder().name('y').value('1').domain('a.com').path('/').build();
      expect(a.hashCode() !== b.hashCode()).assertTrue();
    });

    it('withLastAccessTime', 0, () => {
      const cookie: HiCookie = HiCookie.builder().name('a').value('b').domain('example.org').build();
      const updated: HiCookie = cookie.withLastAccessTime(9999);
      expect(updated.lastAccessTime).assertEqual(9999);
      expect(cookie.lastAccessTime).assertEqual(0);
    });

    it('withValue', 0, () => {
      const cookie: HiCookie = HiCookie.builder().name('a').value('old').domain('example.org').build();
      const updated: HiCookie = cookie.withValue('new');
      expect(updated.value).assertEqual('new');
      expect(cookie.value).assertEqual('old');
    });
  });

  describe('HiCookieSerializer', () => {
    it('serialize_deserialize_roundtrip', 0, () => {
      const original: HiCookie = HiCookie.builder()
        .name('sid')
        .value('abc')
        .expiresAt(5000)
        .domain('example.com')
        .path('/app')
        .secure(true)
        .httpOnly(false)
        .hostOnly(true)
        .sameSite(HiSameSite.STRICT)
        .partitionKey('example.com')
        .creationTime(1000)
        .lastAccessTime(2000)
        .build();
      const line: string = HiCookieSerializer.serialize(original);
      const restored: HiCookie | undefined = HiCookieSerializer.deserialize(line);
      expect(restored !== undefined).assertTrue();
      if (restored !== undefined) {
        expect(restored.name).assertEqual('sid');
        expect(restored.value).assertEqual('abc');
        expect(restored.expiresAt).assertEqual(5000);
        expect(restored.domain).assertEqual('example.com');
        expect(restored.path).assertEqual('/app');
        expect(restored.secure).assertTrue();
        expect(restored.hostOnly).assertTrue();
      }
    });

    it('deserialize_tooFewParts', 0, () => {
      const result: HiCookie | undefined = HiCookieSerializer.deserialize('a\tb');
      expect(result).assertEqual(undefined);
    });

    it('serializeAll_deserializeAll_roundtrip', 0, () => {
      const c1: HiCookie = HiCookie.builder().name('a').value('1').domain('x.com').path('/').build();
      const c2: HiCookie = HiCookie.builder().name('b').value('2').domain('y.com').path('/').build();
      const data: string = HiCookieSerializer.serializeAll([c1, c2]);
      const restored: HiCookie[] = HiCookieSerializer.deserializeAll(data);
      expect(restored.length).assertEqual(2);
      expect(restored[0].name).assertEqual('a');
      expect(restored[1].name).assertEqual('b');
    });

    it('deserializeAll_empty', 0, () => {
      const result: HiCookie[] = HiCookieSerializer.deserializeAll('');
      expect(result.length).assertEqual(0);
    });
  });

  describe('HiCookiePrefixValidator', () => {
    it('shouldReject_securePrefix_onHttp', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('__Secure-id')
        .value('x')
        .domain('example.org').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', false)).assertTrue();
    });

    it('shouldNotReject_securePrefix_onHttps', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('__Secure-id')
        .value('x')
        .secure(true)
        .domain('example.org').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', true)).assertFalse();
    });

    it('shouldReject_hostPrefix_notSecure', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('__Host-id')
        .value('x')
        .domain('example.org').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', false)).assertTrue();
    });

    it('shouldReject_hostPrefix_notHostOnly', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('__Host-id')
        .value('x')
        .hostOnly(false)
        .domain('example.org').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', true)).assertTrue();
    });

    it('shouldReject_hostPrefix_pathNotSlash', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('__Host-id')
        .value('x')
        .hostOnly(true)
        .path('/app')
        .domain('example.org').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', true)).assertTrue();
    });

    it('shouldNotReject_hostPrefix_valid', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('__Host-id')
        .value('x')
        .secure(true)
        .hostOnly(true)
        .path('/')
        .hostOnlyDomain('example.com').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', true)).assertFalse();
    });

    it('shouldNotReject_normalCookie', 0, () => {
      const cookie: HiCookie = HiCookie.builder()
        .name('sid')
        .value('x')
        .domain('example.org').build();
      expect(HiCookiePrefixValidator.shouldReject(cookie, 'example.com', false)).assertFalse();
    });
  });

  describe('HiSameSite', () => {
    it('values', 0, () => {
      expect(HiSameSite.STRICT).assertEqual('Strict');
      expect(HiSameSite.LAX).assertEqual('Lax');
      expect(HiSameSite.NONE).assertEqual('None');
      expect(HiSameSite.UNSPECIFIED).assertEqual('');
    });
  });

  describe('HiCookie.parse', () => {
    it('parse_basic', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'sid=abc123');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.name).assertEqual('sid');
        expect(cookie.value).assertEqual('abc123');
        expect(cookie.domain).assertEqual('example.com');
        expect(cookie.hostOnly).assertTrue();
      }
    });

    it('parse_withDomain', 0, () => {
      const url: HiUrl = HiUrl.parse('https://www.example.com/path');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'id=xyz; domain=example.com');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.domain).assertEqual('example.com');
        expect(cookie.hostOnly).assertFalse();
      }
    });

    it('parse_withPath', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a/b');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'token=val; path=/app');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.path).assertEqual('/app');
      }
    });

    it('parse_defaultPath', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a/b/c');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'x=y');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.path).assertEqual('/a/b');
      }
    });

    it('parse_defaultPath_root', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'x=y');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.path).assertEqual('/');
      }
    });

    it('parse_secure', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'sid=abc; secure');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.secure).assertTrue();
      }
    });

    it('parse_httpOnly', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'sid=abc; httponly');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.httpOnly).assertTrue();
      }
    });

    it('parse_maxAge', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'sid=abc; max-age=3600');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.persistent).assertTrue();
        expect(cookie.expiresAt > Date.now()).assertTrue();
      }
    });

    it('parse_sameSite', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'sid=abc; samesite=strict');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.sameSite).assertEqual(HiSameSite.STRICT);
      }
    });

    it('parse_emptyName_returnsUndefined', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, '=abc');
      expect(cookie).assertEqual(undefined);
    });

    it('parse_noEquals_returnsUndefined', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'noequalssign');
      expect(cookie).assertEqual(undefined);
    });

    it('parse_domainLeadingDot', 0, () => {
      const url: HiUrl = HiUrl.parse('https://www.example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'id=val; domain=.example.com');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.domain).assertEqual('example.com');
      }
    });

    it('parse_secureAndHttpOnly_combined', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie | undefined = HiCookie.parse(url, 'sid=abc; secure; httponly');
      expect(cookie !== undefined).assertTrue();
      if (cookie !== undefined) {
        expect(cookie.secure).assertTrue();
        expect(cookie.httpOnly).assertTrue();
      }
    });
  });

  describe('HiCookie.parseAll', () => {
    it('parseAll_fromHeaders', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const headers: HiHeaders = new HiHeadersBuilder()
        .add('Set-Cookie', 'sid=abc')
        .add('Set-Cookie', 'token=xyz')
        .build();
      const cookies: HiCookie[] = HiCookie.parseAll(url, headers);
      expect(cookies.length).assertEqual(2);
      expect(cookies[0].name).assertEqual('sid');
      expect(cookies[1].name).assertEqual('token');
    });

    it('parseAll_emptyHeaders', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const headers: HiHeaders = new HiHeadersBuilder().build();
      const cookies: HiCookie[] = HiCookie.parseAll(url, headers);
      expect(cookies.length).assertEqual(0);
    });
  });
}
