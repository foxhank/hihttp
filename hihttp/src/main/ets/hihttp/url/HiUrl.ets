import { HiUrlCodec } from './HiUrlCodec';
import { HiUrlBuilder } from './HiUrlBuilder';
import { HiPublicSuffixList } from '../psl/HiPublicSuffixList';

export class HiUrl {
  readonly scheme: string = '';
  readonly encodedUsername: string = '';
  readonly encodedPassword: string = '';
  readonly host: string = '';
  readonly port: number = -1;
  readonly encodedPath: string = '';
  readonly encodedQuery: string | undefined;
  readonly encodedFragment: string | undefined;

  readonly hasQuery: boolean;
  readonly hasFragment: boolean;

  static parse(url: string): HiUrl {
    const builder: HiUrlBuilder = new HiUrlBuilder();
    return builder.parse(url).build();
  }

  static parseOrNull(input: string): HiUrl | undefined {
    try { return HiUrl.parse(input); } catch { return undefined; }
  }

  static builder(): HiUrlBuilder {
    return new HiUrlBuilder();
  }

  constructor(
    scheme: string, encodedUsername: string, encodedPassword: string,
    host: string, port: number, encodedPath: string,
    encodedQuery: string, encodedFragment: string, hasQuery: boolean = encodedQuery.length > 0,
    hasFragment: boolean = encodedFragment.length > 0
  ) {
    this.hasQuery = hasQuery;
    this.hasFragment = hasFragment;
    this.scheme = scheme;
    this.encodedUsername = encodedUsername;
    this.encodedPassword = encodedPassword;
    this.host = host;
    this.port = port === -1 ? (scheme === 'https' ? 443 : 80) : port;
    this.encodedPath = encodedPath.length === 0 ? '/' : encodedPath;
    this.encodedQuery = hasQuery ? encodedQuery : undefined;
    this.encodedFragment = hasFragment ? encodedFragment : undefined;
  }

  get username(): string {
    return HiUrlCodec.percentDecodeStrict(this.encodedUsername);
  }

  get password(): string {
    return HiUrlCodec.percentDecodeStrict(this.encodedPassword);
  }

  get path(): string {
    return HiUrlCodec.percentDecodeStrict(this.encodedPath);
  }

  get query(): string | undefined {
    return this.encodedQuery === undefined ? undefined : HiUrlCodec.percentDecode(this.encodedQuery);
  }

  get fragment(): string | undefined {
    return this.encodedFragment === undefined ? undefined : HiUrlCodec.percentDecodeStrict(this.encodedFragment);
  }

  get isHttps(): boolean {
    return this.scheme === 'https';
  }

  get isHttp(): boolean {
    return this.scheme === 'http';
  }

  get effectivePort(): number {
    if (this.port !== -1) {
      return this.port;
    }
    if (this.isHttps) {
      return 443;
    }
    if (this.isHttp) {
      return 80;
    }
    return -1;
  }

  get pathSize(): number {
    if (this.encodedPath.length === 0) {
      return 0;
    }
    return this.encodedPath.split('/').length - 1;
  }

  get pathSegments(): string[] {
    return this.encodedPathSegments.map((segment: string): string => HiUrlCodec.percentDecodeStrict(segment));
  }

  get encodedPathSegments(): string[] {
    return this.encodedPath.substring(1).split('/');
  }

  queryParameter(name: string): string | undefined {
    if (this.encodedQuery === undefined) {
      return undefined;
    }
    const pairs: string[] = this.encodedQuery.split('&');
    for (let i = 0; i < pairs.length; i++) {
      const pair: string = pairs[i];
      const eqIdx: number = pair.indexOf('=');
      let key: string = '';
      let value: string = '';
      if (eqIdx === -1) {
        key = pair;
        value = '';
      } else {
        key = pair.substring(0, eqIdx);
        value = pair.substring(eqIdx + 1);
      }
      if (HiUrlCodec.percentDecode(key) === name) {
        return eqIdx === -1 ? undefined : HiUrlCodec.percentDecode(value);
      }
    }
    return undefined;
  }

  queryParameterNames(): string[] {
    if (this.encodedQuery === undefined) {
      return [];
    }
    const names: string[] = [];
    const seen: string[] = [];
    const pairs: string[] = this.encodedQuery.split('&');
    for (let i = 0; i < pairs.length; i++) {
      const pair: string = pairs[i];
      const eqIdx: number = pair.indexOf('=');
      let key: string = '';
      if (eqIdx === -1) {
        key = pair;
      } else {
        key = pair.substring(0, eqIdx);
      }
      const decoded: string = HiUrlCodec.percentDecode(key);
      if (seen.indexOf(decoded) === -1) {
        seen.push(decoded);
        names.push(decoded);
      }
    }
    return names;
  }

  queryParameterValues(name: string): (string | undefined)[] {
    if (this.encodedQuery === undefined) {
      return [];
    }
    const values: (string | undefined)[] = [];
    const pairs: string[] = this.encodedQuery.split('&');
    for (let i = 0; i < pairs.length; i++) {
      const pair: string = pairs[i];
      const eqIdx: number = pair.indexOf('=');
      let key: string = '';
      let value: string = '';
      if (eqIdx === -1) {
        key = pair;
        value = '';
      } else {
        key = pair.substring(0, eqIdx);
        value = pair.substring(eqIdx + 1);
      }
      if (HiUrlCodec.percentDecode(key) === name) {
        values.push(eqIdx === -1 ? undefined : HiUrlCodec.percentDecode(value));
      }
    }
    return values;
  }

  querySize(): number {
    if (this.encodedQuery === undefined) {
      return 0;
    }
    return this.encodedQuery.split('&').length;
  }

  queryParameterName(index: number): string {
    if (this.encodedQuery === undefined) {
      throw new Error('Index out of bounds: ' + index);
    }
    const pairs: string[] = this.encodedQuery.split('&');
    if (index < 0 || index >= pairs.length) {
      throw new Error('Index out of bounds: ' + index);
    }
    const eqIdx: number = pairs[index].indexOf('=');
    if (eqIdx === -1) {
      return HiUrlCodec.percentDecode(pairs[index]);
    }
    return HiUrlCodec.percentDecode(pairs[index].substring(0, eqIdx));
  }

  queryParameterValue(index: number): string | undefined {
    if (this.encodedQuery === undefined) {
      throw new Error('Index out of bounds: ' + index);
    }
    const pairs: string[] = this.encodedQuery.split('&');
    if (index < 0 || index >= pairs.length) {
      throw new Error('Index out of bounds: ' + index);
    }
    const eqIdx: number = pairs[index].indexOf('=');
    if (eqIdx === -1) {
      return undefined;
    }
    return HiUrlCodec.percentDecode(pairs[index].substring(eqIdx + 1));
  }

  redact(): string {
    const builder: HiUrlBuilder = this.newBuilder();
    builder.encodedUsername('').encodedPassword('').encodedPath('/...').encodedQuery(undefined).encodedFragment(undefined);
    return builder.build().toString();
  }

  newBuilder(): HiUrlBuilder;
  newBuilder(link: string): HiUrlBuilder | undefined;
  newBuilder(link?: string): HiUrlBuilder | undefined {
    if (link !== undefined) {
      try { return new HiUrlBuilder().parse(link, this); } catch { return undefined; }
    }
    const builder: HiUrlBuilder = new HiUrlBuilder();
    builder.scheme(this.scheme);
    builder.encodedUsername(this.encodedUsername);
    builder.encodedPassword(this.encodedPassword);
    builder.host(this.host);
    builder.port(this.port);
    builder.encodedPath(this.encodedPath);
    builder.encodedQuery(this.hasQuery ? this.encodedQuery : undefined);
    builder.encodedFragment(this.hasFragment ? this.encodedFragment : undefined);
    return builder;
  }

  // RFC 3986 5.x 引用解析。Location 非法时返回 undefined（重定向按无 Location 处理）
  resolve(link: string): HiUrl | undefined {
    try { return new HiUrlBuilder().parse(link, this).build(); } catch { return undefined; }
  }

  topPrivateDomain(): string | undefined {
    if (this.host.length === 0) {
      return undefined;
    }
    // 公共后缀列表（PSL）判定 eTLD+1；未知 TLD 按 '*' 规则取最后两段
    return HiPublicSuffixList.DEFAULT.getEffectiveTldPlusOne(this.host);
  }

  toString(): string {
    const result: string[] = [];
    if (this.scheme.length > 0) {
      result.push(this.scheme);
      result.push(':');
    }
    if (this.host.length > 0) {
      result.push('//');
      if (this.encodedUsername.length > 0 || this.encodedPassword.length > 0) {
        result.push(this.encodedUsername);
        if (this.encodedPassword.length > 0) {
          result.push(':');
          result.push(this.encodedPassword);
        }
        result.push('@');
      }
      result.push(this.host.includes(':') ? '[' + this.host + ']' : this.host);
      if (this.port !== (this.isHttps ? 443 : 80)) {
        result.push(':');
        result.push(this.port.toString());
      }
    }
    if (this.encodedPath.length > 0) {
      result.push(this.encodedPath);
    }
    if (this.encodedQuery !== undefined) {
      result.push('?');
      result.push(this.encodedQuery);
    }
    if (this.encodedFragment !== undefined) {
      result.push('#');
      result.push(this.encodedFragment);
    }
    return result.join('');
  }

  equals(other: HiUrl): boolean {
    return this.toString() === other.toString();
  }

  static resolvePath(baseEncodedPath: string, relativeEncodedPath: string): string {
    const lastSlash: number = baseEncodedPath.lastIndexOf('/');
    if (lastSlash === -1) {
      return '/' + relativeEncodedPath;
    }
    const basePath: string = baseEncodedPath.substring(0, lastSlash + 1);
    const raw: string = basePath + relativeEncodedPath;
    const segments: string[] = raw.split('/');
    const resolved: string[] = [];
    for (let i: number = 0; i < segments.length; i++) {
      const seg: string = segments[i];
      if (seg === '..') {
        if (resolved.length > 0 && resolved[resolved.length - 1] !== '..') {
          resolved.pop();
        }
      } else if (seg !== '.') {
        resolved.push(seg);
      }
    }
    // '..' 越过根会弹出开头的空段（即 '/' 哨兵），必须补回前导斜杠
    const joined: string = resolved.join('/');
    if (!joined.startsWith('/')) {
      return '/' + joined;
    }
    return joined;
  }
}
