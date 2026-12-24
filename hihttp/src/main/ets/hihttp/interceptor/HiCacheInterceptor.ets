import { HiProtocol } from '../protocol/HiProtocol';
import { HiInterceptor, HiChain } from './HiInterceptor';
import { HiRequest } from '../request/HiRequest';
import { HiResponse, HiResponseBuilder } from '../response/HiResponse';
import { HiResponseBody } from '../response/HiResponseBody';
import { HiCacheStore } from '../cache/HiCacheStore';
import { HiCacheKey } from '../cache/HiCacheKey';
import { HiCacheStrategy } from '../cache/HiCacheStrategy';
import { HiCacheInvalidator } from '../cache/HiCacheInvalidator';
import { HiCacheValidator } from '../cache/HiCacheValidator';
import { HiSatisfactionFailedEvent } from '../event/HiEventListener';

export class HiCacheInterceptor implements HiInterceptor {
  private readonly cache: HiCacheStore | undefined;

  constructor(cache?: HiCacheStore) {
    this.cache = cache;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    const request: HiRequest = chain.request();
    const cache: HiCacheStore | undefined = this.cache;
    const cacheRequest: HiRequest = HiCacheKey.requestForCache(request);
    const key: string = HiCacheKey.key(cacheRequest);
    let candidate: HiResponse | undefined = cache !== undefined && cacheRequest.method === 'GET'
      ? await cache.get(key) : undefined;
    if (candidate !== undefined && !HiCacheKey.varyMatches(candidate, cacheRequest)) {
      candidate = undefined;
    }
    const now: number = Date.now();
    const strategy: HiCacheStrategy = HiCacheStrategy.compute(now, request, candidate);
    cache?.trackResponse(strategy);
    const cached: HiResponse | undefined = strategy.cacheResponse;
    const network: HiRequest | undefined = strategy.networkRequest;
    if (network === undefined) {
      if (cached !== undefined) {
        return cached.newBuilder().request(request).cacheResponse(HiCacheInterceptor.metadata(cached)).build();
      }
      const response: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).request(request).code(504)
        .message('Unsatisfiable Request (only-if-cached)').sentRequestAtMillis(-1)
        .receivedResponseAtMillis(now).build();
      chain.eventListener().satisfactionFailed(new HiSatisfactionFailedEvent(chain.call(), now, response));
      return response;
    }

    const result: HiResponse = await chain.proceed(network);
    const networkMetadata: HiResponse = HiCacheInterceptor.metadata(result);
    const cachedMetadata: HiResponse | undefined = cached !== undefined ? HiCacheInterceptor.metadata(cached) : undefined;
    if (cache !== undefined) {
      if (result.code === 304 && cached !== undefined) {
        cache.trackConditionalCacheHit();
        const merged: HiResponse = await cache.update(key, result, cached);
        result.close();
        return merged.newBuilder().request(request).cacheResponse(cachedMetadata).networkResponse(networkMetadata).build();
      }
      if (HiCacheInvalidator.shouldInvalidate(cacheRequest.method)) {
        await HiCacheInvalidator.invalidate(cache, request, result);
      } else if (HiCacheValidator.isCacheable(result, cacheRequest)) {
        await cache.put(key, cacheRequest, result.newBuilder().request(cacheRequest).build());
      }
    }
    return result.newBuilder().cacheResponse(cachedMetadata).networkResponse(networkMetadata).build();
  }

  private static metadata(response: HiResponse): HiResponse {
    return response.newBuilder().body(HiResponseBody.empty()).networkResponse(undefined).cacheResponse(undefined)
      .priorResponse(undefined).build();
  }
}
