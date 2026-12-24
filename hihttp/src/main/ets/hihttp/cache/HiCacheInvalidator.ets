import { HiUrl } from '../url/HiUrl';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCacheStore } from './HiCacheStore';
import { HiCacheKey } from './HiCacheKey';

export class HiCacheInvalidator {
  static async invalidate(cache: HiCacheStore, request: HiRequest, _response: HiResponse): Promise<void> {
    await cache.remove(HiCacheKey.keyOf('GET', request.url.toString()));
  }

  static shouldInvalidate(method: string): boolean {
    return method === 'POST' || method === 'PUT' || method === 'DELETE' || method === 'PATCH' || method === 'MOVE';
  }
}
