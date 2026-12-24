import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiSha256 } from '../util/HiSha256';
import { HiUrlCodec } from '../url/HiUrlCodec';

export class HiCacheKey {
  static key(request: HiRequest): string {
    return HiCacheKey.keyOf(request.method, request.url.toString());
  }

  static requestForCache(request: HiRequest): HiRequest {
    if (request.cacheUrlOverride.length > 0 &&
      (request.method === 'GET' || request.method === 'POST' || request.method === 'QUERY')) {
      return request.newBuilder().get().urlString(request.cacheUrlOverride).cacheUrlOverride('').build();
    }
    return request;
  }

  static keyOf(method: string, url: string): string {
    return HiSha256.sha256Hex(HiUrlCodec.utf8BytesOf(method + ' ' + url));
  }

  static rawKey(request: HiRequest): string {
    return request.method + ' ' + request.url.toString();
  }

  static varyFields(response: HiResponse): string[] {
    const fields: string[] = response.headers.values('Vary').join(',').split(',');
    const names: string[] = [];
    for (let i: number = 0; i < fields.length; i++) {
      const name: string = fields[i].trim().toLowerCase();
      if (name.length > 0 && names.indexOf(name) < 0) { names.push(name); }
    }
    return names;
  }

  static varyMatches(cached: HiResponse, request: HiRequest): boolean {
    const fields: string[] = HiCacheKey.varyFields(cached);
    for (let i: number = 0; i < fields.length; i++) {
      const field: string = fields[i];
      const stored: string[] = cached.request.headers.values(field);
      const current: string[] = request.headers.values(field);
      if (field === '*' || stored.length !== current.length) { return false; }
      for (let j: number = 0; j < current.length; j++) {
        if (stored[j] !== current[j]) { return false; }
      }
    }
    return true;
  }
}
