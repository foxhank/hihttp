import { HiCacheControl } from './HiCacheControl';

export class HiFreshnessCalculator {
  static computeFreshnessLifetime(responseHeaders: string[], now: number): number {
    let maxAge: number = -1;
    let expires: number = -1;
    let date: number = -1;

    for (let i: number = 0; i < responseHeaders.length; i += 2) {
      const name: string = responseHeaders[i].toLowerCase();
      const value: string = responseHeaders[i + 1];
      if (name === 'cache-control') {
        const cc: HiCacheControl = HiCacheControl.parse(value);
        if (cc.maxAgeSeconds !== -1) {
          maxAge = cc.maxAgeSeconds;
        }
      } else if (name === 'expires') {
        expires = HiFreshnessCalculator.parseDate(value);
      } else if (name === 'date') {
        date = HiFreshnessCalculator.parseDate(value);
      }
    }

    if (maxAge !== -1) {
      return maxAge;
    }

    if (expires !== -1) {
      const dateMs: number = date !== -1 ? date : now;
      const delta: number = (expires - dateMs) / 1000;
      return delta > 0 ? delta : 0;
    }

    return 0;
  }

  static isFresh(freshnessLifetime: number, currentAge: number, requestCacheControl: HiCacheControl, mustRevalidate: boolean = false): boolean {
    if (requestCacheControl.noCache) {
      return false;
    }
    const lifetime: number = requestCacheControl.maxAgeSeconds < 0 ? freshnessLifetime :
      Math.min(freshnessLifetime, requestCacheControl.maxAgeSeconds);
    const maxStale: number = mustRevalidate ? 0 : Math.max(0, requestCacheControl.maxStaleSeconds);
    return currentAge + Math.max(0, requestCacheControl.minFreshSeconds) < lifetime + maxStale;
  }

  // RFC 9111 4.2.2 启发式：取 10% (Date - Last-Modified)，单位秒。
  // 任一日期缺失或区间为负时不做启发（返回 0，交由条件请求验证）
  static computeHeuristicFreshness(servedDateMillis: number, lastModifiedMillis: number): number {
    if (servedDateMillis === -1 || lastModifiedMillis === -1) {
      return 0;
    }
    const deltaSeconds: number = (servedDateMillis - lastModifiedMillis) / 1000;
    if (deltaSeconds > 0) {
      return deltaSeconds / 10;
    }
    return 0;
  }

  private static parseDate(value: string): number {
    try {
      return Date.parse(value);
    } catch (e) {
      return -1;
    }
  }
}
