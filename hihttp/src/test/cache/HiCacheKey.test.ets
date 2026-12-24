import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { describe, it, expect } from '@ohos/hypium';
import { HiCacheKey } from '../../main/ets/hihttp/cache/HiCacheKey';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

function responseFor(url: string, headers: HiHeadersBuilder, requestHeaders: HiHeadersBuilder): HiResponse {
  const req: HiRequest = HiRequest.builder().url(HiUrl.parse(url)).headers(requestHeaders.build()).build();
  return new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
    .request(req)
    .code(200)
    .headers(headers.build())
    .body(HiResponseBody.empty())
    .build();
}

export default function hiCacheKeyTest() {
  describe('HiCacheKey varyMatches', () => {
    it('no_vary_always_matches', 0, () => {
      const cached: HiResponse = responseFor('https://example.com/',
        new HiHeadersBuilder(), new HiHeadersBuilder());
      const request: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Accept-Language', 'zh-CN')
        .build();
      expect(HiCacheKey.varyMatches(cached, request)).assertTrue();
    });

    it('vary_field_equal_matches', 0, () => {
      // 缓存响应对应的请求也带该头且值相同
      const cached: HiResponse = responseFor('https://example.com/',
        new HiHeadersBuilder().add('Vary', 'Accept-Language'),
        new HiHeadersBuilder().add('Accept-Language', 'zh-CN'));
      const same: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Accept-Language', 'zh-CN')
        .build();
      expect(HiCacheKey.varyMatches(cached, same)).assertTrue();
    });

    it('vary_field_differs_misses', 0, () => {
      const cached: HiResponse = responseFor('https://example.com/',
        new HiHeadersBuilder().add('Vary', 'Accept-Language'),
        new HiHeadersBuilder().add('Accept-Language', 'zh-CN'));
      const different: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Accept-Language', 'en-US')
        .build();
      expect(HiCacheKey.varyMatches(cached, different)).assertFalse();
    });

    it('vary_field_missing_vs_present_misses', 0, () => {
      const cached: HiResponse = responseFor('https://example.com/',
        new HiHeadersBuilder().add('Vary', 'Authorization'),
        new HiHeadersBuilder().add('Authorization', 'Bearer old'));
      const noAuth: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const withAuth: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .header('Authorization', 'Bearer x')
        .build();
      expect(HiCacheKey.varyMatches(cached, withAuth)).assertFalse();
      expect(HiCacheKey.varyMatches(cached, noAuth)).assertFalse();
    });

    it('vary_star_never_matches', 0, () => {
      const cached: HiResponse = responseFor('https://example.com/',
        new HiHeadersBuilder().add('Vary', '*'), new HiHeadersBuilder());
      const request: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      expect(HiCacheKey.varyMatches(cached, request)).assertFalse();
    });

    it('vary_comparison_is_case_insensitive', 0, () => {
      const cached: HiResponse = responseFor('https://example.com/',
        new HiHeadersBuilder().add('Vary', 'Accept-Encoding'),
        new HiHeadersBuilder().add('Accept-Encoding', 'gzip'));
      const request: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .header('ACCEPT-ENCODING', 'gzip')
        .build();
      expect(HiCacheKey.varyMatches(cached, request)).assertTrue();
    });

    it('rawKey_readable', 0, () => {
      const request: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/p')).build();
      expect(HiCacheKey.rawKey(request)).assertEqual('GET https://example.com/p');
    });
  });
}
