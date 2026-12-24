import { HiHeaders } from '../headers/HiHeaders';

export class HiCacheControl {
  private headerValue: string | undefined = undefined;
  readonly noCache: boolean;
  readonly noStore: boolean;
  readonly maxAgeSeconds: number;
  readonly sMaxAgeSeconds: number;
  readonly isPrivate: boolean;
  readonly isPublic: boolean;
  readonly maxStaleSeconds: number;
  readonly minFreshSeconds: number;
  readonly onlyIfCached: boolean;
  readonly noTransform: boolean;
  readonly immutable: boolean;
  readonly mustRevalidate: boolean;

  constructor(
    noCache: boolean, noStore: boolean, maxAgeSeconds: number, maxStaleSeconds: number,
    minFreshSeconds: number, onlyIfCached: boolean, noTransform: boolean,
    immutable: boolean, mustRevalidate: boolean,
    sMaxAgeSeconds: number, isPrivate: boolean, isPublic: boolean
  ) {
    this.noCache = noCache;
    this.noStore = noStore;
    this.maxAgeSeconds = maxAgeSeconds;
    this.sMaxAgeSeconds = sMaxAgeSeconds;
    this.isPrivate = isPrivate;
    this.isPublic = isPublic;
    this.maxStaleSeconds = maxStaleSeconds;
    this.minFreshSeconds = minFreshSeconds;
    this.onlyIfCached = onlyIfCached;
    this.noTransform = noTransform;
    this.immutable = immutable;
    this.mustRevalidate = mustRevalidate;
  }

  static parse(header: string): HiCacheControl {
    let noCache: boolean = false;
    let noStore: boolean = false;
    let maxAgeSeconds: number = -1;
    let sMaxAgeSeconds: number = -1;
    let isPrivate: boolean = false;
    let isPublic: boolean = false;
    let maxStaleSeconds: number = -1;
    let minFreshSeconds: number = -1;
    let onlyIfCached: boolean = false;
    let noTransform: boolean = false;
    let immutable: boolean = false;
    let mustRevalidate: boolean = false;

    let pos: number = 0;
    while (pos < header.length) {
      const nameStart: number = pos;
      pos = HiCacheControl.until(header, pos, '=,;');
      const name: string = header.substring(nameStart, pos).trim().toLowerCase();
      let value: string = '';
      if (header[pos] === '=') {
        pos++;
        while (header[pos] === ' ' || header.charCodeAt(pos) === 9) { pos++; }
        if (header[pos] === '"') {
          const start: number = ++pos;
          pos = HiCacheControl.until(header, pos, '"');
          value = header.substring(start, pos);
          if (pos < header.length) { pos++; }
        } else {
          const start: number = pos;
          pos = HiCacheControl.until(header, pos, ',;');
          value = header.substring(start, pos).trim();
        }
      }
      if (name === 'max-age') { maxAgeSeconds = HiCacheControl.parseSeconds(value); }
      else if (name === 's-maxage') { sMaxAgeSeconds = HiCacheControl.parseSeconds(value); }
      else if (name === 'max-stale') { maxStaleSeconds = HiCacheControl.parseSeconds(value, 2147483647); }
      else if (name === 'min-fresh') { minFreshSeconds = HiCacheControl.parseSeconds(value); }
      else if (name === 'no-cache') { noCache = true; }
      else if (name === 'no-store') { noStore = true; }
      else if (name === 'only-if-cached') { onlyIfCached = true; }
      else if (name === 'no-transform') { noTransform = true; }
      else if (name === 'immutable') { immutable = true; }
      else if (name === 'must-revalidate') { mustRevalidate = true; }
      else if (name === 'private') { isPrivate = true; }
      else if (name === 'public') { isPublic = true; }
      if (header[pos] === ',' || header[pos] === ';') { pos++; }
    }

    const parsed: HiCacheControl = new HiCacheControl(noCache, noStore, maxAgeSeconds, maxStaleSeconds,
      minFreshSeconds, onlyIfCached, noTransform, immutable, mustRevalidate,
      sMaxAgeSeconds, isPrivate, isPublic);
    parsed.headerValue = header;
    return parsed;
  }

  static parseHeaders(headers: HiHeaders): HiCacheControl {
    const directives: string[] = [];
    let preserve: boolean = true;
    headers.forEach((name: string, value: string): void => {
      if (name.toLowerCase() === 'pragma') { preserve = false; directives.push(value); }
      else if (name.toLowerCase() === 'cache-control') { directives.push(value); }
    });
    const result: HiCacheControl = HiCacheControl.parse(directives.join(','));
    if (!preserve || directives.length !== 1) { result.headerValue = undefined; }
    return result;
  }

  toString(): string {
    if (this.headerValue !== undefined) { return this.headerValue; }
    // 指令输出顺序对齐 OkHttp CacheControl.toString
    const parts: string[] = [];
    if (this.noCache) { parts.push('no-cache'); }
    if (this.noStore) { parts.push('no-store'); }
    if (this.maxAgeSeconds !== -1) { parts.push('max-age=' + this.maxAgeSeconds); }
    if (this.sMaxAgeSeconds !== -1) { parts.push('s-maxage=' + this.sMaxAgeSeconds); }
    if (this.isPrivate) { parts.push('private'); }
    if (this.isPublic) { parts.push('public'); }
    if (this.mustRevalidate) { parts.push('must-revalidate'); }
    if (this.maxStaleSeconds !== -1) { parts.push('max-stale=' + this.maxStaleSeconds); }
    if (this.minFreshSeconds !== -1) { parts.push('min-fresh=' + this.minFreshSeconds); }
    if (this.onlyIfCached) { parts.push('only-if-cached'); }
    if (this.noTransform) { parts.push('no-transform'); }
    if (this.immutable) { parts.push('immutable'); }
    return parts.join(', ');
  }

  newBuilder(): HiCacheControlBuilder {
    return new HiCacheControlBuilder()
      .noCache(this.noCache)
      .noStore(this.noStore)
      .maxAgeSeconds(this.maxAgeSeconds)
      .sMaxAgeSeconds(this.sMaxAgeSeconds)
      .isPrivate(this.isPrivate)
      .isPublic(this.isPublic)
      .maxStaleSeconds(this.maxStaleSeconds)
      .minFreshSeconds(this.minFreshSeconds)
      .onlyIfCached(this.onlyIfCached)
      .noTransform(this.noTransform)
      .immutable(this.immutable)
      .mustRevalidate(this.mustRevalidate);
  }

  private static until(s: string, pos: number, stops: string): number {
    while (pos < s.length) {
      for (let i: number = 0; i < stops.length; i++) {
        if (s[pos] === stops[i]) { return pos; }
      }
      pos++;
    }
    return pos;
  }

  private static parseSeconds(value: string, fallback: number = -1): number {
    if (!/^[+-]?[0-9]+$/.test(value)) { return fallback; }
    const magnitude: string = value.replace(/^[+-]?0*/, '');
    const limit: string = value.startsWith('-') ? '9223372036854775808' : '9223372036854775807';
    if (magnitude.length > 19 || (magnitude.length === 19 && magnitude > limit)) { return fallback; }
    return Math.max(0, Math.min(2147483647, Number(value)));
  }

  static readonly FORCE_NETWORK: HiCacheControl = new HiCacheControl(
    true, false, -1, -1, -1, false, false, false, false, -1, false, false
  );
  static readonly FORCE_CACHE: HiCacheControl = new HiCacheControl(
    false, false, -1, 2147483647, -1, true, false, false, false, -1, false, false
  );
}

export class HiCacheControlBuilder {
  private p_noCache: boolean = false;
  private p_noStore: boolean = false;
  private p_maxAgeSeconds: number = -1;
  private p_sMaxAgeSeconds: number = -1;
  private p_isPrivate: boolean = false;
  private p_isPublic: boolean = false;
  private p_maxStaleSeconds: number = -1;
  private p_minFreshSeconds: number = -1;
  private p_onlyIfCached: boolean = false;
  private p_noTransform: boolean = false;
  private p_immutable: boolean = false;
  private p_mustRevalidate: boolean = false;

  noCache(v: boolean): HiCacheControlBuilder { this.p_noCache = v; return this; }
  noStore(v: boolean): HiCacheControlBuilder { this.p_noStore = v; return this; }
  maxAgeSeconds(v: number): HiCacheControlBuilder { this.p_maxAgeSeconds = v; return this; }
  sMaxAgeSeconds(v: number): HiCacheControlBuilder { this.p_sMaxAgeSeconds = v; return this; }
  isPrivate(v: boolean): HiCacheControlBuilder { this.p_isPrivate = v; return this; }
  isPublic(v: boolean): HiCacheControlBuilder { this.p_isPublic = v; return this; }
  maxStaleSeconds(v: number): HiCacheControlBuilder { this.p_maxStaleSeconds = v; return this; }
  minFreshSeconds(v: number): HiCacheControlBuilder { this.p_minFreshSeconds = v; return this; }
  onlyIfCached(v: boolean): HiCacheControlBuilder { this.p_onlyIfCached = v; return this; }
  noTransform(v: boolean): HiCacheControlBuilder { this.p_noTransform = v; return this; }
  immutable(v: boolean): HiCacheControlBuilder { this.p_immutable = v; return this; }
  mustRevalidate(v: boolean): HiCacheControlBuilder { this.p_mustRevalidate = v; return this; }

  build(): HiCacheControl {
    return new HiCacheControl(
      this.p_noCache, this.p_noStore, this.p_maxAgeSeconds, this.p_maxStaleSeconds,
      this.p_minFreshSeconds, this.p_onlyIfCached, this.p_noTransform,
      this.p_immutable, this.p_mustRevalidate,
      this.p_sMaxAgeSeconds, this.p_isPrivate, this.p_isPublic
    );
  }
}
