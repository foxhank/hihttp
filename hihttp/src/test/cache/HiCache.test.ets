import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { describe, it, expect } from '@ohos/hypium';
import { HiCache } from '../../main/ets/hihttp/cache/HiCache';
import { HiCacheValidator } from '../../main/ets/hihttp/cache/HiCacheValidator';
import { HiCacheKey } from '../../main/ets/hihttp/cache/HiCacheKey';
import { HiCacheStrategy } from '../../main/ets/hihttp/cache/HiCacheStrategy';
import { HiCacheInvalidator } from '../../main/ets/hihttp/cache/HiCacheInvalidator';
import { HiAgeCalculator } from '../../main/ets/hihttp/cache/HiAgeCalculator';
import { HiFreshnessCalculator } from '../../main/ets/hihttp/cache/HiFreshnessCalculator';
import { HiCacheControl } from '../../main/ets/hihttp/cache/HiCacheControl';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiRequestBody } from '../../main/ets/hihttp/request/HiRequestBody';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

function testRequest(url: string, method: string = 'GET'): HiRequest {
  return HiRequest.builder().url(HiUrl.parse(url)).method(method, undefined).build();
}

function testResponse(url: string, code: number, body: string, headerNames?: string[],
  headerValues?: string[]): HiResponse {
  const builder: HiResponseBuilder = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1)
    .request(testRequest(url))
    .code(code)
    .message('OK');
  if (headerNames !== undefined && headerValues !== undefined) {
    const hb: HiHeadersBuilder = new HiHeadersBuilder();
    for (let i: number = 0; i < headerNames.length; i++) {
      hb.add(headerNames[i], headerValues[i]);
    }
    builder.headers(hb.build());
  }
  return builder.body(HiResponseBody.create(undefined, body)).build();
}

export default function hiCacheTest() {
  describe('HiCacheValidator', () => {
    it('isCacheable_200', 0, () => {
      const resp: HiResponse = testResponse('http://example.com/', 200, 'data');
      expect(HiCacheValidator.isCacheable(resp, testRequest('http://example.com/'))).assertTrue();
    });

    it('isCacheable_404', 0, () => {
      const resp: HiResponse = testResponse('http://example.com/', 404, 'nope');
      expect(HiCacheValidator.isCacheable(resp, testRequest('http://example.com/'))).assertTrue();
    });

    it('isNotCacheable_noStore', 0, () => {
      const resp: HiResponse = testResponse('http://example.com/', 200, 'data',
        ['Cache-Control'], ['no-store']);
      expect(HiCacheValidator.isCacheable(resp, testRequest('http://example.com/'))).assertFalse();
    });

    it('isNotCacheable_502', 0, () => {
      const resp: HiResponse = testResponse('http://example.com/', 502, 'bad gateway');
      expect(HiCacheValidator.isCacheable(resp, testRequest('http://example.com/'))).assertFalse();
    });

    it('hasConditions_ifModifiedSince', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('http://example.com/'))
        .header('If-Modified-Since', 'Wed, 21 Oct 2015 07:28:00 GMT')
        .build();
      expect(HiCacheValidator.hasConditions(req)).assertTrue();
    });

    it('hasConditions_none', 0, () => {
      expect(HiCacheValidator.hasConditions(testRequest('http://example.com/'))).assertFalse();
    });
  });

  describe('HiCache', () => {
    it('put_and_get', 0, async () => {
      const cache: HiCache = new HiCache();
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'hello'));
      const got: HiResponse | undefined = await cache.get('k');
      expect(got !== undefined).assertTrue();
      expect(got !== undefined && got.code).assertEqual(200);
      expect(got !== undefined && got.body.string()).assertEqual('hello');
    });

    it('get_missing_returns_undefined', 0, async () => {
      const cache: HiCache = new HiCache();
      expect(await cache.get('missing') === undefined).assertTrue();
    });

    it('remove', 0, async () => {
      const cache: HiCache = new HiCache();
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'x'));
      await cache.remove('k');
      expect(await cache.get('k') === undefined).assertTrue();
      expect(cache.entryCount()).assertEqual(0);
    });

    it('size', 0, async () => {
      const cache: HiCache = new HiCache();
      // 无自定义头：估算体积 = body 字节数
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, '12345'));
      expect(cache.size()).assertEqual(5);
    });

    it('clear', 0, async () => {
      const cache: HiCache = new HiCache();
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'x'));
      await cache.clear();
      expect(cache.entryCount()).assertEqual(0);
      expect(cache.size()).assertEqual(0);
    });

    it('put_overwrites_existing', 0, async () => {
      const cache: HiCache = new HiCache();
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'first'));
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'second'));
      const got: HiResponse | undefined = await cache.get('k');
      expect(got !== undefined && got.body.string()).assertEqual('second');
      // 覆盖不得虚增体积统计
      expect(cache.size()).assertEqual(6);
      expect(cache.writeSuccessCount()).assertEqual(2);
    });

    it('requestCount_initial', 0, () => {
      expect(new HiCache().requestCount()).assertEqual(0);
    });

    it('trackResponse_networkOnly', 0, () => {
      const cache: HiCache = new HiCache();
      const req: HiRequest = testRequest('http://example.com/');
      const strategy: HiCacheStrategy = new HiCacheStrategy(req, undefined);
      cache.trackResponse(strategy);
      expect(cache.requestCount()).assertEqual(1);
      expect(cache.networkCount()).assertEqual(1);
      expect(cache.hitCount()).assertEqual(0);
    });

    it('trackResponse_cacheHit', 0, () => {
      const cache: HiCache = new HiCache();
      const resp: HiResponse = testResponse('http://example.com/', 200, 'x');
      const strategy: HiCacheStrategy = new HiCacheStrategy(undefined, resp);
      cache.trackResponse(strategy);
      expect(cache.requestCount()).assertEqual(1);
      expect(cache.hitCount()).assertEqual(1);
      expect(cache.networkCount()).assertEqual(0);
    });

    it('trackConditionalCacheHit', 0, () => {
      const cache: HiCache = new HiCache();
      cache.trackConditionalCacheHit();
      expect(cache.hitCount()).assertEqual(1);
    });

    it('writeSuccessCount', 0, async () => {
      const cache: HiCache = new HiCache();
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'x'));
      expect(cache.writeSuccessCount()).assertEqual(1);
      expect(cache.writeAbortCount()).assertEqual(0);
    });

    it('close_preserves_data_and_marks_closed', 0, async () => {
      const cache: HiCache = new HiCache();
      await cache.put('k', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'x'));
      cache.close();
      expect(cache.isClosed()).assertTrue();
      // 关闭后写入被拒（flush 语义：已有数据保留但不接受新写）
      await cache.put('k2', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'y'));
      expect(cache.writeSuccessCount()).assertEqual(1);
    });

    it('lru_evicts_least_recently_used', 0, async () => {
      // 每条 4 字节 body 无额外头：容量 10 最多容纳两条
      const cache: HiCache = new HiCache(10);
      await cache.put('a', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'aaaa'));
      await cache.put('b', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'bbbb'));
      // 命中 a 刷新其访问序号，使 b 成为 LRU
      await cache.get('a');
      await cache.put('c', testRequest('http://example.com/'),
        testResponse('http://example.com/', 200, 'cccc'));
      expect(await cache.get('a') !== undefined).assertTrue();
      expect(await cache.get('b') === undefined).assertTrue();
      expect(await cache.get('c') !== undefined).assertTrue();
    });

    it('update_writes_merged_headers_back', 0, async () => {
      const cache: HiCache = new HiCache();
      const url: string = 'http://example.com/';
      await cache.put('k', testRequest(url),
        testResponse(url, 200, 'body', ['ETag', 'X-Old'], ['"v1"', '1']));
      const network: HiResponse = testResponse(url, 304, '',
        ['ETag', 'X-New', 'Content-Length'], ['"v2"', '2', '999']);
      const cached: HiResponse | undefined = await cache.get('k');
      expect(cached !== undefined).assertTrue();
      if (cached === undefined) {
        return;
      }
      await cache.update('k', network, cached);
      const merged: HiResponse | undefined = await cache.get('k');
      expect(merged !== undefined && merged.header('ETag')).assertEqual('"v2"');
      expect(merged !== undefined && merged.header('X-New')).assertEqual('2');
      // content-length/content-encoding 不参与合并（304 无实体）
      expect(merged !== undefined && merged.header('Content-Length') === undefined).assertTrue();
    });
  });

  describe('HiCacheInvalidator', () => {
    it('shouldInvalidate_POST', 0, () => {
      expect(HiCacheInvalidator.shouldInvalidate('POST')).assertTrue();
    });

    it('shouldInvalidate_PUT', 0, () => {
      expect(HiCacheInvalidator.shouldInvalidate('PUT')).assertTrue();
    });

    it('shouldInvalidate_DELETE', 0, () => {
      expect(HiCacheInvalidator.shouldInvalidate('DELETE')).assertTrue();
    });

    it('shouldNotInvalidate_GET', 0, () => {
      expect(HiCacheInvalidator.shouldInvalidate('GET')).assertFalse();
    });

    it('invalidate_removes_request_url_and_location', 0, async () => {
      const cache: HiCache = new HiCache();
      const target: string = 'http://example.com/item';
      await cache.put(HiCacheKey.keyOf('GET', target), testRequest(target),
        testResponse(target, 200, 'cached'));
      const postReq: HiRequest = HiRequest.builder().urlString(target).post(HiRequestBody.createEmpty()).build();
      const postResp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(postReq)
        .code(201)
        .headers(new HiHeadersBuilder().add('Location', '/item').build())
        .body(HiResponseBody.empty())
        .build();
      await HiCacheInvalidator.invalidate(cache, postReq, postResp);
      expect(await cache.get(HiCacheKey.keyOf('GET', target)) === undefined).assertTrue();
    });
  });

  describe('HiAgeCalculator', () => {
    it('computeAge_basic', 0, () => {
      // 无 Date/Age 头：current_age = 响应耗时 + 本地驻留，均为秒
      // sent=0, received=2000, now=5000 -> 2s + 3s = 5s
      const age: number = HiAgeCalculator.computeAge(0, 2000, 5000, -1, -1);
      expect(age).assertClose(5, 0.0001);
    });

    it('computeAge_withDateHeader', 0, () => {
      // Date 显示响应在接收前 10s 生成，Age 头 3s 取较大者 10s；
      // 传输 0.1s + 驻留 1s -> 11.1s
      const received: number = 10000;
      const age: number = HiAgeCalculator.computeAge(9900, received, 11000, 0, 3);
      expect(age).assertClose(11.1, 0.0001);
    });

    it('computeAge_never_negative', 0, () => {
      // Date 晚于接收时间（时钟偏移）时按 0 计：仅剩 1s 本地驻留
      const age: number = HiAgeCalculator.computeAge(1000, 1000, 2000, 5000, -1);
      expect(age).assertClose(1, 0.0001);
    });
  });

  describe('HiFreshnessCalculator', () => {
    it('computeFreshnessLifetime_maxAge', 0, () => {
      const lifetime: number = HiFreshnessCalculator.computeFreshnessLifetime(
        ['cache-control', 'max-age=60'], Date.now());
      expect(lifetime).assertEqual(60);
    });

    it('computeFreshnessLifetime_noHeaders', 0, () => {
      expect(HiFreshnessCalculator.computeFreshnessLifetime([], Date.now())).assertEqual(0);
    });

    it('isFresh_fresh', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('');
      expect(HiFreshnessCalculator.isFresh(100, 10, cc)).assertTrue();
    });

    it('isFresh_stale', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('');
      expect(HiFreshnessCalculator.isFresh(10, 100, cc)).assertFalse();
    });

    it('isFresh_minFresh_blocks_near_expiry', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('min-fresh=30');
      // 剩余寿命 20s < min-fresh 30s -> 不算新鲜
      expect(HiFreshnessCalculator.isFresh(30, 10, cc)).assertFalse();
    });

    it('computeHeuristicFreshness_ten_percent_of_date_minus_last_modified', 0, () => {
      // 10 天 -> 864000s -> 启发式 86400s
      const tenDaysMs: number = 10 * 24 * 3600 * 1000;
      expect(HiFreshnessCalculator.computeHeuristicFreshness(tenDaysMs, 0)).assertEqual(86400);
    });

    it('computeHeuristicFreshness_missing_dates_is_zero', 0, () => {
      expect(HiFreshnessCalculator.computeHeuristicFreshness(-1, 0)).assertEqual(0);
      expect(HiFreshnessCalculator.computeHeuristicFreshness(100, -1)).assertEqual(0);
    });
  });

  describe('HiCacheKey', () => {
    it('key_is_hex_hash_and_directory_safe', 0, () => {
      const key: string = HiCacheKey.key(testRequest('http://example.com/a?b=1'));
      expect(key.length).assertEqual(64);
      const hexPattern: RegExp = /^[0-9a-f]{64}$/;
      expect(hexPattern.test(key)).assertTrue();
    });

    it('different_methods_differ', 0, () => {
      const url: string = 'http://example.com/x';
      expect(HiCacheKey.keyOf('GET', url) === HiCacheKey.keyOf('POST', url)).assertFalse();
    });
  });
}
