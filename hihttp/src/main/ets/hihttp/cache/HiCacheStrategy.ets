import { HiCacheControl } from './HiCacheControl';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiFreshnessCalculator } from './HiFreshnessCalculator';
import { HiAgeCalculator } from './HiAgeCalculator';
import { HiCacheKey } from './HiCacheKey';
import { HiCacheValidator } from './HiCacheValidator';

export class HiCacheStrategy {
  readonly networkRequest: HiRequest | undefined;
  readonly cacheResponse: HiResponse | undefined;

  constructor(networkRequest: HiRequest | undefined, cacheResponse: HiResponse | undefined) {
    this.networkRequest = networkRequest;
    this.cacheResponse = cacheResponse;
  }

  static compute(now: number, request: HiRequest, cacheResponse: HiResponse | undefined): HiCacheStrategy {
    const candidate: HiCacheStrategy = HiCacheStrategy.candidate(now, request, cacheResponse);
    if (request.cacheControl.onlyIfCached && candidate.networkRequest !== undefined) {
      return new HiCacheStrategy(undefined, undefined);
    }
    return candidate;
  }

  private static candidate(now: number, request: HiRequest, cacheResponse: HiResponse | undefined): HiCacheStrategy {
    if (cacheResponse === undefined) {
      return new HiCacheStrategy(request, undefined);
    }

    // 注意：不做 OkHttp 的 handshake 缺失检查。rcp 传输层不暴露 TLS 握手信息，
    // hihttp 的缓存条目（内存/磁盘）handshake 恒为 undefined；若照搬该检查，
    // HTTPS 响应将永不命中缓存。条目可信性由写入时的 isCacheable 校验保证。
    if (!HiCacheValidator.isCacheable(cacheResponse, HiCacheKey.requestForCache(request))) {
      return new HiCacheStrategy(request, undefined);
    }

    const requestCc: HiCacheControl = request.cacheControl;
    const responseCc: HiCacheControl = cacheResponse.cacheControl;

    if (requestCc.noCache || HiCacheValidator.hasConditions(request)) {
      return new HiCacheStrategy(request, undefined);
    }

    const age: number = HiAgeCalculator.computeAge(
      cacheResponse.sentRequestAtMillis, cacheResponse.receivedResponseAtMillis,
      now, cacheResponse.headers.getDate('Date') ?? -1,
      HiCacheStrategy.parseAgeHeader(cacheResponse.header('Age'))
    );

    const served: number = cacheResponse.headers.getDate('Date') ?? -1;
    const expires: number = cacheResponse.headers.getDate('Expires') ?? -1;
    let freshnessLifetime: number = 0;
    if (responseCc.maxAgeSeconds >= 0) {
      freshnessLifetime = responseCc.maxAgeSeconds;
    } else if (expires !== -1) {
      const base: number = served !== -1 ? served : cacheResponse.receivedResponseAtMillis;
      freshnessLifetime = Math.max(0, (expires - base) / 1000);
    } else if (!cacheResponse.request.url.hasQuery) {
      freshnessLifetime = HiFreshnessCalculator.computeHeuristicFreshness(
        served !== -1 ? served : cacheResponse.sentRequestAtMillis, cacheResponse.headers.getDate('Last-Modified') ?? -1);
    }
    if (!responseCc.noCache && HiFreshnessCalculator.isFresh(freshnessLifetime, age, requestCc, responseCc.mustRevalidate)) {
      return new HiCacheStrategy(undefined, cacheResponse);
    }

    if (requestCc.onlyIfCached) {
      return new HiCacheStrategy(undefined, undefined);
    }

    const etag: string | undefined = cacheResponse.header('ETag');
    if (etag !== undefined) {
      return new HiCacheStrategy(request.newBuilder().header('If-None-Match', etag).build(), cacheResponse);
    }
    const name: string = cacheResponse.headers.getDate('Last-Modified') !== undefined ? 'Last-Modified' : 'Date';
    if (cacheResponse.headers.getDate(name) !== undefined) {
      return new HiCacheStrategy(request.newBuilder().header('If-Modified-Since', cacheResponse.headers.getOrEmpty(name)).build(), cacheResponse);
    }
    return new HiCacheStrategy(request, undefined);
  }

  // Age 头（秒）；缺失或非法返回 -1
  private static parseAgeHeader(value: string | undefined): number {
    if (value === undefined) {
      return -1;
    }
    const parsed: number = parseInt(value, 10);
    if (isNaN(parsed) || parsed < 0) {
      return -1;
    }
    return parsed;
  }

}
