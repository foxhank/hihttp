// 移植自 OkHttp HttpUrlTest.kt（com.squareup.okhttp3）：沿用原测试名与期望值。
// 行为已知的偏差（无效输入返回 null 的用例）不在此范围：HiUrl.parse 设计为抛错/宽松。
import { describe, it, expect } from '@ohos/hypium';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

export default function httpUrlOkHttpTest() {
  describe('HttpUrl (ported from OkHttp HttpUrlTest)', () => {
    it('query_component_is_not_a_query_string', 0, () => {
      const base = HiUrl.parse('https://example.org/a%2Fb/tail');
      const url = base.newBuilder().addQueryParameter('q', 'a+b&c=d').removePathSegment(1).build();
      expect(url.toString()).assertEqual('https://example.org/a%2Fb?q=a%2Bb%26c%3Dd');
      expect(url.querySize()).assertEqual(1);
      expect(base.resolve('//example.net?x=1')?.toString()).assertEqual('https://example.net/?x=1');
      expect(url.resolve('?')?.toString()).assertEqual('https://example.org/a%2Fb?');
    });
    it('parseHostAlsoMatchesDynamicHost', 0, () => {
      const url: HiUrl = HiUrl.parse('http://hOsTnAmE/');
      expect(url.host).assertEqual('hostname');
    });

    it('parseReturnsAbsoluteUrlWithDefaultPort', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host:80/');
      expect(url.port).assertEqual(80);
      expect(url.toString().indexOf(":80/")).assertEqual(-1);
      expect(url.effectivePort).assertEqual(80);
    });

    it('parseReturnsAbsoluteUrlWithHttpsDefaultPort', 0, () => {
      const url: HiUrl = HiUrl.parse('https://host:443/');
      expect(url.port).assertEqual(443);
      expect(url.toString().indexOf(":443/")).assertEqual(-1);
      expect(url.effectivePort).assertEqual(443);
    });

    it('parseAbsoluteUrlWithExplicitPort', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host:65535/');
      expect(url.port).assertEqual(65535);
      expect(url.effectivePort).assertEqual(65535);
    });

    it('emptyPathIsRoot', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host');
      expect(url.encodedPath).assertEqual('/');
      expect(url.toString()).assertEqual('http://host/');
    });

    it('parseCanonicalizesSpacesInPath', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a b');
      expect(url.encodedPath).assertEqual('/a%20b');
    });

    it('parseDoesNotDoubleEncodePercentInPath', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a%20b');
      expect(url.encodedPath).assertEqual('/a%20b');
    });

    it('parseKeepsPlusInPath', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a+b');
      expect(url.encodedPath).assertEqual('/a+b');
    });

    it('parseCanonicalizesSpacesInQuery', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a?b c');
      expect(url.encodedQuery).assertEqual('b%20c');
    });

    it('parseKeepsPlusInQuery', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a?b+c');
      expect(url.encodedQuery).assertEqual('b+c');
    });

    it('parsePreservesSpacesInFragment', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/#a b');
      expect(url.encodedFragment).assertEqual('a b');
    });

    it('parseDoesNotDoubleEncodeEncodedQuery', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a?b%20c');
      expect(url.encodedQuery).assertEqual('b%20c');
    });

    it('parseSchemeLowercased', 0, () => {
      const url: HiUrl = HiUrl.parse('HTTP://host/');
      expect(url.scheme).assertEqual('http');
      expect(url.isHttp).assertTrue();
    });

    it('parseHttpsScheme', 0, () => {
      const url: HiUrl = HiUrl.parse('HTTPS://host/');
      expect(url.scheme).assertEqual('https');
      expect(url.isHttps).assertTrue();
    });

    it('queryParameterDecodes', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/?a=b%20c');
      expect(url.queryParameter('a')).assertEqual('b c');
    });

    it('queryParameterMissingReturnsNull', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/?a=b');
      expect(url.queryParameter('c') === undefined).assertTrue();
    });

    it('queryParameterValuesReturnsAll', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/?a=1&a=2');
      expect(url.queryParameterValues('a').length).assertEqual(2);
      expect(url.queryParameterValues('a')[0]).assertEqual('1');
      expect(url.queryParameterValues('a')[1]).assertEqual('2');
    });

    it('redactRemovesUserInfo', 0, () => {
      const url: HiUrl = HiUrl.parse('http://user:pass@host/path');
      expect(url.redact()).assertEqual('http://host/...');
    });

    it('resolveRelativePath', 0, () => {
      const base: HiUrl = HiUrl.parse('http://host/foo');
      const resolved: HiUrl | undefined = base.resolve('bar');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.toString()).assertEqual('http://host/bar');
      }
    });

    it('resolveRelativePathWithDotDot', 0, () => {
      const base: HiUrl = HiUrl.parse('http://host/a/b/c');
      const resolved: HiUrl | undefined = base.resolve('../d');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.toString()).assertEqual('http://host/a/d');
      }
    });

    it('resolveAbsolutePath', 0, () => {
      const base: HiUrl = HiUrl.parse('http://host/a/b');
      const resolved: HiUrl | undefined = base.resolve('/new');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.toString()).assertEqual('http://host/new');
      }
    });

    it('resolveAbsoluteUrlReplacesEverything', 0, () => {
      const base: HiUrl = HiUrl.parse('http://host/a/b');
      const resolved: HiUrl | undefined = base.resolve('https://other.com/x');
      expect(resolved !== undefined).assertTrue();
      if (resolved !== undefined) {
        expect(resolved.toString()).assertEqual('https://other.com/x');
      }
    });

    it('topPrivateDomain', 0, () => {
      expect(HiUrl.parse('http://developer.android.com/').topPrivateDomain()).assertEqual('android.com');
      expect(HiUrl.parse('http://www.example.co.uk/').topPrivateDomain()).assertEqual('example.co.uk');
    });

    it('topPrivateDomainOnPublicSuffixReturnsNull', 0, () => {
      expect(HiUrl.parse('http://co.uk/').topPrivateDomain() === undefined).assertTrue();
    });

    it('pathSegments', 0, () => {
      const url: HiUrl = HiUrl.parse('http://host/a/bc');
      const segments: string[] = url.pathSegments;
      expect(segments.length).assertEqual(2);
      expect(segments[0]).assertEqual('a');
      expect(segments[1]).assertEqual('bc');
    });
  });
}
