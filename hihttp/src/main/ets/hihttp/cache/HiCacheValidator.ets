import { HiCacheKey } from './HiCacheKey';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCacheControl } from './HiCacheControl';

export class HiCacheValidator {
  static validate(serverResponse: HiResponse, now: number): boolean {
    const cacheControl: HiCacheControl = HiCacheControl.parse(serverResponse.header('Cache-Control') ?? '');
    if (cacheControl.noStore) {
      return false;
    }
    if (cacheControl.noCache) {
      return false;
    }
    return true;
  }

  static isCacheable(response: HiResponse, request: HiRequest): boolean {
    if (request.method !== 'GET' || HiCacheKey.varyFields(response).indexOf('*') >= 0) { return false; }
    const code: number = response.code;
    if (code !== 200 && code !== 203 && code !== 204 && code !== 300 &&
        code !== 301 && code !== 404 && code !== 405 && code !== 410 &&
        code !== 414 && code !== 501 && code !== 308 && code !== 302 && code !== 307) {
      return false;
    }

    const cc: HiCacheControl = response.cacheControl;
    if ((code === 302 || code === 307) && response.header('Expires') === undefined &&
      cc.maxAgeSeconds === -1 && !cc.isPrivate && !cc.isPublic) { return false; }
    if (cc.noStore) {
      return false;
    }

    const reqCc: HiCacheControl = request.cacheControl;
    if (reqCc.noStore) {
      return false;
    }

    return true;
  }

  static hasConditions(request: HiRequest): boolean {
    return request.header('If-Modified-Since') !== undefined ||
           request.header('If-None-Match') !== undefined ||
           request.header('If-Match') !== undefined ||
           request.header('If-Unmodified-Since') !== undefined;
  }
}
