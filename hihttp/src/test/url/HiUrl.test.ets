import { describe, beforeAll, it, expect } from '@ohos/hypium';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';
import { HiUrlBuilder } from '../../main/ets/hihttp/url/HiUrlBuilder';
import { HiUrlCodec } from '../../main/ets/hihttp/url/HiUrlCodec';

export default function hiUrlTest() {
  describe('HiUrlCodec', () => {
    it('percentEncode_ascii', 0, () => {
      expect(HiUrlCodec.percentEncode('hello', [])).assertEqual('hello');
    });
    it('percentEncode_space', 0, () => {
      expect(HiUrlCodec.percentEncode('a b', [])).assertEqual('a%20b');
    });
    it('percentEncode_chinese', 0, () => {
      const encoded: string = HiUrlCodec.percentEncode('你', []);
      expect(encoded.indexOf('%') === 0).assertTrue();
    });
    it('percentDecode_basic', 0, () => {
      expect(HiUrlCodec.percentDecode('hello')).assertEqual('hello');
    });
    it('percentDecode_encoded', 0, () => {
      expect(HiUrlCodec.percentDecode('a%20b')).assertEqual('a b');
    });
    it('percentDecode_plus', 0, () => {
      expect(HiUrlCodec.percentDecode('a+b')).assertEqual('a b');
    });
    it('hexToInt_upper', 0, () => {
      expect(HiUrlCodec.hexToInt('2F')).assertEqual(47);
    });
    it('hexToInt_lower', 0, () => {
      expect(HiUrlCodec.hexToInt('3a')).assertEqual(58);
    });
    it('intToHex_255', 0, () => {
      expect(HiUrlCodec.intToHex(255)).assertEqual('FF');
    });
    it('canonicalize_doubleEncode', 0, () => {
      expect(HiUrlCodec.canonicalize('a%20b', [])).assertEqual('a%20b');
    });
  });

  describe('HiUrl', () => {
    it('parse_https_simple', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path');
      expect(url.scheme).assertEqual('https');
      expect(url.host).assertEqual('example.com');
      expect(url.path).assertEqual('/path');
      expect(url.isHttps).assertTrue();
      expect(url.effectivePort).assertEqual(443);
    });
    it('parse_http_with_port', 0, () => {
      const url: HiUrl = HiUrl.parse('http://example.com:8080/path');
      expect(url.scheme).assertEqual('http');
      expect(url.port).assertEqual(8080);
      expect(url.effectivePort).assertEqual(8080);
    });
    it('parse_http_default_port_stripped', 0, () => {
      const url: HiUrl = HiUrl.parse('http://example.com:80/path');
      expect(url.port).assertEqual(80);
      expect(url.toString().indexOf(":80/")).assertEqual(-1);
      expect(url.effectivePort).assertEqual(80);
    });
    it('parse_https_default_port_stripped', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com:443/path');
      expect(url.port).assertEqual(443);
      expect(url.toString().indexOf(":443/")).assertEqual(-1);
    });
    it('parse_with_query', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path?key=value&a=b');
      expect(url.queryParameter('key')).assertEqual('value');
      expect(url.queryParameter('a')).assertEqual('b');
    });
    it('parse_with_fragment', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path#section');
      expect(url.fragment).assertEqual('section');
    });
    it('parse_with_userinfo', 0, () => {
      const url: HiUrl = HiUrl.parse('https://user:pass@example.com/path');
      expect(url.username).assertEqual('user');
      expect(url.password).assertEqual('pass');
    });
    it('parse_encoded_query', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path?name=%E4%BD%A0');
      expect(url.queryParameter('name')).assertEqual('你');
    });
    it('queryParameterNames_dedup', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com?a=1&b=2&a=3');
      const names: string[] = url.queryParameterNames();
      expect(names.length).assertEqual(2);
      expect(names[0]).assertEqual('a');
      expect(names[1]).assertEqual('b');
    });
    it('queryParameterValues_multi', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com?a=1&a=2');
      const values: (string | undefined)[] = url.queryParameterValues('a');
      expect(values.length).assertEqual(2);
      expect(values[0]).assertEqual('1');
      expect(values[1]).assertEqual('2');
    });
    it('querySize', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com?a=1&b=2&c=3');
      expect(url.querySize()).assertEqual(3);
    });
    it('querySize_empty', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/path');
      expect(url.querySize()).assertEqual(0);
    });
    it('pathSize', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a/b/c');
      expect(url.pathSize).assertEqual(3);
    });
    it('pathSegments', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a/b/c');
      const segs: string[] = url.pathSegments;
      expect(segs.length).assertEqual(3);
      expect(segs[0]).assertEqual('a');
      expect(segs[1]).assertEqual('b');
      expect(segs[2]).assertEqual('c');
    });
    it('pathSegments_empty', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/');
      expect(url.pathSegments.length).assertEqual(1);
      expect(url.pathSegments[0]).assertEqual('');
    });
    it('encodedPathSegments', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a%20b/c');
      const segs: string[] = url.encodedPathSegments;
      expect(segs.length).assertEqual(2);
      expect(segs[0]).assertEqual('a%20b');
      expect(segs[1]).assertEqual('c');
    });
    it('pathSegments_decoded', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com/a%20b/c');
      const segs: string[] = url.pathSegments;
      expect(segs[0]).assertEqual('a b');
    });
    it('toString_roundtrip', 0, () => {
      const raw: string = 'https://example.com/path?key=value#frag';
      const url: HiUrl = HiUrl.parse(raw);
      expect(url.toString()).assertEqual(raw);
    });
    it('resolve_absolute', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a/b');
      const resolved: HiUrl | undefined = base.resolve('https://other.com/x');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.host).assertEqual('other.com');
      }
    });
    it('resolve_relative', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a/b');
      const resolved: HiUrl | undefined = base.resolve('/x/y');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.path).assertEqual('/x/y');
      }
    });
    it('resolve_relative_no_slash', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a/b');
      const resolved: HiUrl | undefined = base.resolve('c');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.encodedPath).assertEqual('/a/c');
      }
    });
    it('resolve_dotdot', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a/b/c');
      const resolved: HiUrl | undefined = base.resolve('../d');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.encodedPath).assertEqual('/a/d');
      }
    });
    it('topPrivateDomain', 0, () => {
      const url: HiUrl = HiUrl.parse('https://www.example.com/path');
      expect(url.topPrivateDomain()).assertEqual('example.com');
    });
    it('topPrivateDomain_tooShort', 0, () => {
      const url: HiUrl = HiUrl.parse('https://localhost/path');
      expect(url.topPrivateDomain()).assertEqual(undefined);
    });
    it('equals_same', 0, () => {
      const a: HiUrl = HiUrl.parse('https://example.com/path');
      const b: HiUrl = HiUrl.parse('https://example.com/path');
      expect(a.equals(b)).assertTrue();
    });
    it('equals_diff', 0, () => {
      const a: HiUrl = HiUrl.parse('https://example.com/a');
      const b: HiUrl = HiUrl.parse('https://example.com/b');
      expect(a.equals(b)).assertFalse();
    });
    it('isHttp', 0, () => {
      const url: HiUrl = HiUrl.parse('http://example.com');
      expect(url.isHttp).assertTrue();
      expect(url.isHttps).assertFalse();
    });
    it('queryParameterName_index', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com?a=1&b=2');
      expect(url.queryParameterName(0)).assertEqual('a');
      expect(url.queryParameterName(1)).assertEqual('b');
    });
    it('queryParameterValue_index', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com?a=1&b=2');
      expect(url.queryParameterValue(0)).assertEqual('1');
      expect(url.queryParameterValue(1)).assertEqual('2');
    });
    it('redact', 0, () => {
      const url: HiUrl = HiUrl.parse('https://user:pass@example.com/path?key=val');
      const redacted: string = url.redact();
      expect(redacted.indexOf('user') === -1).assertTrue();
      expect(redacted.indexOf('pass') === -1).assertTrue();
      expect(redacted.indexOf('example.com') !== -1).assertTrue();
    });
  });

  describe('HiUrlBuilder', () => {
    it('build_basic', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/path')
        .build();
      expect(url.scheme).assertEqual('https');
      expect(url.host).assertEqual('example.com');
    });
    it('addQueryParameter', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .addQueryParameter('key', 'value')
        .addQueryParameter('a', 'b')
        .build();
      expect(url.queryParameter('key')).assertEqual('value');
      expect(url.queryParameter('a')).assertEqual('b');
    });
    it('setQueryParameter_overwrite', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .addQueryParameter('key', 'old')
        .setQueryParameter('key', 'new')
        .build();
      expect(url.queryParameter('key')).assertEqual('new');
    });
    it('removeAllQueryParameters', 0, () => {
      const builder: HiUrlBuilder = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .addQueryParameter('key', 'value')
        .addQueryParameter('other', 'data')
        .removeAllQueryParameters('key');
      const url: HiUrl = builder.build();
      expect(url.queryParameter('key')).assertEqual(undefined);
      expect(url.queryParameter('other')).assertEqual('data');
    });
    it('port_default80_stripped', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('http')
        .host('example.com')
        .path('/')
        .port(80)
        .build();
      expect(url.port).assertEqual(80);
      expect(url.toString().indexOf(":80/")).assertEqual(-1);
    });
    it('port_default443_stripped', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .port(443)
        .build();
      expect(url.port).assertEqual(443);
      expect(url.toString().indexOf(":443/")).assertEqual(-1);
    });
    it('build_no_scheme_throws', 0, () => {
      let threw: boolean = false;
      try {
        new HiUrlBuilder().host('example.com').path('/').build();
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
    it('build_no_host_throws', 0, () => {
      let threw: boolean = false;
      try {
        new HiUrlBuilder().scheme('https').path('/').build();
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
    it('newBuilder_roundtrip', 0, () => {
      const url: HiUrl = HiUrl.parse('https://user:pass@example.com:8080/p?q=1#f');
      const rebuilt: HiUrl = url.newBuilder().build();
      expect(url.toString()).assertEqual(rebuilt.toString());
    });
    it('encodedPath_no_slash_throws', 0, () => {
      let threw: boolean = false;
      try {
        new HiUrlBuilder().encodedPath('noslash');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
    it('fragment', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .fragment('section')
        .build();
      expect(url.fragment).assertEqual('section');
    });
    it('addPathSegment', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addPathSegment('a')
        .addPathSegment('b')
        .build();
      expect(url.path).assertEqual('/a/b');
    });
    it('addPathSegments', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addPathSegments('x/y')
        .build();
      expect(url.path).assertEqual('/x/y');
    });
    it('addEncodedPathSegment', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addEncodedPathSegment('a%20b')
        .build();
      expect(url.encodedPath).assertEqual('/a%20b');
    });
    it('addEncodedPathSegments', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addEncodedPathSegments('x%20y/z')
        .build();
      expect(url.encodedPath).assertEqual('/x%20y/z');
    });
    it('setPathSegment', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addPathSegment('a')
        .addPathSegment('b')
        .setPathSegment(0, 'x')
        .build();
      expect(url.path).assertEqual('/x/b');
    });
    it('setEncodedPathSegment', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addPathSegment('a')
        .setEncodedPathSegment(0, 'x%20y')
        .build();
      expect(url.encodedPath).assertEqual('/x%20y');
    });
    it('removePathSegment', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .addPathSegment('a')
        .addPathSegment('b')
        .addPathSegment('c')
        .removePathSegment(1)
        .build();
      expect(url.path).assertEqual('/a/c');
    });
    it('setEncodedQueryParameter', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .addEncodedQueryParameter('key', 'val1')
        .setEncodedQueryParameter('key', 'val2')
        .build();
      expect(url.queryParameter('key')).assertEqual('val2');
    });
    it('removeAllEncodedQueryParameters', 0, () => {
      const url: HiUrl = new HiUrlBuilder()
        .scheme('https')
        .host('example.com')
        .path('/')
        .addEncodedQueryParameter('key', 'val')
        .removeAllEncodedQueryParameters('key')
        .build();
      expect(url.queryParameter('key')).assertEqual(undefined);
    });
  });
}
