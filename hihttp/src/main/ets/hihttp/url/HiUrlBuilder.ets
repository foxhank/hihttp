import { asciiHostname } from './HiIdna';
import { canonicalIpv6 } from './HiIpv6';
import { HiUrl } from './HiUrl';
import { HiUrlCodec } from './HiUrlCodec';

export class HiUrlBuilder {
  private p_scheme: string = '';
  private p_encodedUsername: string = '';
  private p_encodedPassword: string = '';
  private p_host: string = '';
  private p_port: number = -1;
  private p_encodedPath: string = '';
  private p_encodedQuery: string = '';
  private p_encodedFragment: string = '';

  private queryPresent: boolean = false;
  get hasQuery(): boolean { return this.queryPresent; }
  private fragmentPresent: boolean = false;
  get hasFragment(): boolean { return this.fragmentPresent; }

  // 只读访问器：供 HiUrl.resolve/newBuilder 消费解析结果
  getScheme(): string { return this.p_scheme; }
  getEncodedUsername(): string { return this.p_encodedUsername; }
  getEncodedPassword(): string { return this.p_encodedPassword; }
  getHost(): string { return this.p_host; }
  getPort(): number { return this.p_port; }
  getEncodedPath(): string { return this.p_encodedPath; }
  getEncodedFragment(): string { return this.p_encodedFragment; }

  scheme(scheme: string): HiUrlBuilder {
    const lower: string = scheme.toLowerCase();
    if (lower !== 'http' && lower !== 'https') { throw new Error('Unsupported scheme: ' + scheme); }
    this.p_scheme = lower;
    return this;
  }

  username(username: string): HiUrlBuilder {
    // userinfo 组件：':' 与 '@' 必须编码，否则破坏 authority 结构
    this.p_encodedUsername = HiUrlCodec.userInfo(username, false);
    return this;
  }

  password(password: string): HiUrlBuilder {
    this.p_encodedPassword = HiUrlCodec.userInfo(password, false);
    return this;
  }

  host(host: string): HiUrlBuilder {
    const decoded: string = HiUrlCodec.percentDecodeStrict(host);
    if (decoded.includes(':')) { this.p_host = canonicalIpv6(decoded); }
    else {
      if (decoded.length === 0 || /[\[\]#%/?@]/.test(decoded) || decoded.includes(String.fromCharCode(92))) {
        throw new Error('Invalid host');
      }
      HiUrlBuilder.validateHost(decoded);
      this.p_host = asciiHostname(decoded);
    }
    return this;
  }

  port(port: number): HiUrlBuilder {
    if (port !== -1 && (port < 1 || port > 65535)) {
      throw new Error('Invalid port: ' + port);
    }
    this.p_port = port;
    return this;
  }

  encodedUsername(encodedUsername: string): HiUrlBuilder {
    this.p_encodedUsername = HiUrlCodec.userInfo(encodedUsername, true);
    return this;
  }

  encodedPassword(encodedPassword: string): HiUrlBuilder {
    this.p_encodedPassword = HiUrlCodec.userInfo(encodedPassword, true);
    return this;
  }

  encodedPath(encodedPath: string): HiUrlBuilder {
    if (!encodedPath.startsWith('/')) {
      throw new Error('encodedPath must start with /: ' + encodedPath);
    }
    this.p_encodedPath = '/';
    this.appendSegments(encodedPath.substring(1), true);
    return this;
  }

  path(path: string): HiUrlBuilder {
    if (!path.startsWith('/')) {
      throw new Error('path must start with /: ' + path);
    }
    this.p_encodedPath = HiUrlCodec.canonicalize(path, ['/', '\\']);
    return this;
  }

  private pushPathSegment(input: string, encoded: boolean, trailingSlash: boolean): void {
    const value: string = HiUrlCodec.pathSegment(input, encoded);
    const parts: string[] = this.getEncodedPathSegmentList();
    const dot: string = value.toLowerCase().replace(/%2e/g, '.');
    if (dot === '.') { return; }
    if (dot === '..') {
      const removed: string | undefined = parts.pop();
      if (removed === '' && parts.length > 0) { parts.pop(); }
      parts.push('');
    } else {
      if (parts.length > 0 && parts[parts.length - 1] === '') { parts.pop(); }
      parts.push(value);
      if (trailingSlash) { parts.push(''); }
    }
    this.p_encodedPath = '/' + parts.join('/');
  }

  addPathSegment(pathSegment: string): HiUrlBuilder {
    this.pushPathSegment(pathSegment, false, false);
    return this;
  }

  addPathSegments(pathSegments: string): HiUrlBuilder {
    return this.appendSegments(pathSegments, false);
  }

  addEncodedPathSegment(encodedPathSegment: string): HiUrlBuilder {
    this.pushPathSegment(encodedPathSegment, true, false);
    return this;
  }

  addEncodedPathSegments(encodedPathSegments: string): HiUrlBuilder {
    return this.appendSegments(encodedPathSegments, true);
  }

  private appendSegments(input: string, encoded: boolean): HiUrlBuilder {
    const parts: string[] = input.split('\\').join('/').split('/');
    for (let i: number = 0; i < parts.length; i++) {
      this.pushPathSegment(parts[i], encoded, i + 1 < parts.length);
    }
    return this;
  }

  setPathSegment(index: number, pathSegment: string): HiUrlBuilder {
    return this.replaceSegment(index, HiUrlCodec.pathSegment(pathSegment, false));
  }

  setEncodedPathSegment(index: number, encodedPathSegment: string): HiUrlBuilder {
    return this.replaceSegment(index, HiUrlCodec.pathSegment(encodedPathSegment, true));
  }

  private replaceSegment(index: number, encoded: string): HiUrlBuilder {
    const segments: string[] = this.getEncodedPathSegmentList();
    const dot: string = encoded.replace(/%2e/ig, '.');
    if (!Number.isInteger(index) || index < 0 || index >= segments.length || dot === '.' || dot === '..') {
      throw new Error('Invalid path segment or index: ' + index);
    }
    segments[index] = encoded;
    this.p_encodedPath = '/' + segments.join('/');
    return this;
  }

  removePathSegment(index: number): HiUrlBuilder {
    const segments: string[] = this.getEncodedPathSegmentList();
    if (!Number.isInteger(index) || index < 0 || index >= segments.length) {
      throw new Error('Index out of bounds: ' + index);
    }
    const newSegments: string[] = [];
    for (let i: number = 0; i < segments.length; i++) {
      if (i !== index) {
        newSegments.push(segments[i]);
      }
    }
    if (newSegments.length === 0) {
      this.p_encodedPath = '/';
    } else {
      this.p_encodedPath = '/' + newSegments.join('/');
    }
    return this;
  }

  encodedQuery(encodedQuery: string | undefined): HiUrlBuilder {
    this.queryPresent = encodedQuery !== undefined;
    this.p_encodedQuery = HiUrlCodec.wholeQuery(encodedQuery ?? '', true);
    return this;
  }

  query(query: string): HiUrlBuilder {
    this.queryPresent = true;
    this.p_encodedQuery = HiUrlCodec.wholeQuery(query, false);
    return this;
  }

  getQuery(): string {
    if (this.p_encodedQuery.length === 0) {
      return '';
    }
    return HiUrlCodec.percentDecode(this.p_encodedQuery);
  }

  getEncodedQuery(): string {
    return this.p_encodedQuery;
  }

  addQueryParameter(name: string, value?: string): HiUrlBuilder {
    return this.appendParam(HiUrlCodec.queryComponent(name, false),
      value === undefined ? undefined : HiUrlCodec.queryComponent(value, false));
  }

  addEncodedQueryParameter(name: string, value?: string): HiUrlBuilder {
    return this.appendParam(HiUrlCodec.queryComponent(name, true),
      value === undefined ? undefined : HiUrlCodec.queryComponent(value, true));
  }

  private appendParam(name: string, value?: string): HiUrlBuilder {
    if (this.hasQuery) { this.p_encodedQuery += '&'; }
    this.queryPresent = true;
    this.p_encodedQuery += name + (value === undefined ? '' : '=' + value);
    return this;
  }

  removeAllQueryParameters(name: string): HiUrlBuilder {
    return this.removeEncoded(HiUrlCodec.queryComponent(name, false));
  }

  private removeEncoded(encodedName: string): HiUrlBuilder {
    const pairs: string[] = this.p_encodedQuery.split('&');
    const kept: string[] = [];
    for (let i: number = 0; i < pairs.length; i++) {
      const pair: string = pairs[i];
      const eqIdx: number = pair.indexOf('=');
      let key: string = '';
      if (eqIdx === -1) {
        key = pair;
      } else {
        key = pair.substring(0, eqIdx);
      }
      if (key !== encodedName) {
        kept.push(pair);
      }
    }
    this.queryPresent = this.hasQuery && kept.length > 0;
    this.p_encodedQuery = kept.join('&');
    return this;
  }

  setQueryParameter(name: string, value: string): HiUrlBuilder {
    this.removeAllQueryParameters(name);
    this.addQueryParameter(name, value);
    return this;
  }

  setEncodedQueryParameter(encodedName: string, encodedValue: string): HiUrlBuilder {
    this.removeAllEncodedQueryParameters(encodedName);
    this.addEncodedQueryParameter(encodedName, encodedValue);
    return this;
  }

  removeAllEncodedQueryParameters(encodedName: string): HiUrlBuilder {
    return this.removeEncoded(HiUrlCodec.queryComponent(encodedName, true));
  }

  encodedFragment(encodedFragment: string | undefined): HiUrlBuilder {
    this.fragmentPresent = encodedFragment !== undefined;
    this.p_encodedFragment = HiUrlCodec.fragment(encodedFragment ?? '', true);
    return this;
  }

  fragment(fragment: string): HiUrlBuilder {
    // fragment = *( pchar / "/" / "?" )，'#' 必须编码
    this.fragmentPresent = true;
    this.p_encodedFragment = HiUrlCodec.fragment(fragment, false);
    return this;
  }

  parse(input: string, base?: HiUrl): HiUrlBuilder {
    const url: string = input.replace(/^[ \t\r\n\f]+|[ \t\r\n\f]+$/g, '');
    const scheme: RegExpExecArray | null = /^([a-zA-Z][a-zA-Z0-9+.-]*):/.exec(url);
    let pos: number = 0;
    if (scheme !== null) {
      this.scheme(scheme[1]);
      pos = scheme[0].length;
    } else if (base !== undefined) {
      this.scheme(base.scheme);
    } else {
      throw new Error('scheme is required');
    }
    const pathEnd: number = HiUrlBuilder.findOf(url, '?#', pos);
    // Backslash is a separator only in the authority and path.
    const path: string = url.substring(pos, pathEnd).split(String.fromCharCode(92)).join('/');
    let slashCount: number = 0;
    while (path[slashCount] === '/') { slashCount++; }
    this.encodedFragment(undefined);
    this.encodedQuery(undefined);
    if (slashCount >= 2 || base === undefined || base.scheme !== this.p_scheme) {
      const start: number = slashCount;
      const slash: number = path.indexOf('/', start);
      this.p_encodedUsername = '';
      this.p_encodedPassword = '';
      this.p_port = -1;
      HiUrlBuilder.parseAuthorityInto(slash < 0 ? path.substring(start) : path.substring(start, slash), this);
      this.p_encodedPath = '/';
      if (slash >= 0) { this.appendSegments(path.substring(slash + 1), true); }
    } else {
      this.p_encodedUsername = base.encodedUsername;
      this.p_encodedPassword = base.encodedPassword;
      this.p_host = base.host;
      this.p_port = base.port;
      this.p_encodedPath = base.encodedPath;
      if (path.length === 0) {
        this.encodedQuery(base.hasQuery ? base.encodedQuery : undefined);
      } else if (path.startsWith('/')) {
        this.encodedPath(path);
      } else {
        this.p_encodedPath = base.encodedPath.substring(0, base.encodedPath.lastIndexOf('/') + 1);
        this.appendSegments(path, true);
      }
    }
    pos = pathEnd;
    if (url[pos] === '?') {
      const end: number = HiUrlBuilder.findOf(url, '#', pos + 1);
      this.encodedQuery(url.substring(pos + 1, end));
      pos = end;
    }
    if (url[pos] === '#') { this.encodedFragment(url.substring(pos + 1)); }
    return this;
  }

  build(): HiUrl {
    if (this.p_scheme.length === 0) {
      throw new Error('scheme is required');
    }
    if (this.p_host.length === 0) {
      throw new Error('host is required');
    }
    return new HiUrl(
      this.p_scheme, this.p_encodedUsername, this.p_encodedPassword,
      this.p_host, this.p_port, this.p_encodedPath, this.p_encodedQuery, this.p_encodedFragment, this.hasQuery, this.hasFragment
    );
  }

  private getEncodedPathSegmentList(): string[] {
    return this.p_encodedPath.substring(1).split('/');
  }

    private static parseAuthorityInto(authority: string, builder: HiUrlBuilder): void {
      let userInfoEnd: number = authority.lastIndexOf('@');
      if (userInfoEnd !== -1) {
        const userInfo: string = authority.substring(0, userInfoEnd);
        const colonIdx: number = userInfo.indexOf(':');
        if (colonIdx !== -1) {
          builder.encodedUsername(userInfo.substring(0, colonIdx));
          builder.encodedPassword(userInfo.substring(colonIdx + 1));
        } else {
          builder.encodedUsername(userInfo);
        }
        userInfoEnd++;
      } else {
        userInfoEnd = 0;
      }

      const hostPart: string = authority.substring(userInfoEnd);
      let portStr: string = '';

      if (hostPart.startsWith('[')) {
        const closeBracket: number = hostPart.indexOf(']');
        if (closeBracket === -1) {
          throw new Error('Invalid host: ' + hostPart);
        }
        builder.p_host = hostPart.substring(0, closeBracket + 1);
        if (closeBracket + 1 < hostPart.length) {
          if (hostPart[closeBracket + 1] !== ':') { throw new Error('Invalid IPv6 authority'); }
          portStr = hostPart.substring(closeBracket + 2);
        }
      } else {
        const colonIdx: number = hostPart.lastIndexOf(':');
        if (colonIdx !== -1) {
          builder.p_host = hostPart.substring(0, colonIdx);
          portStr = hostPart.substring(colonIdx + 1);
        } else {
          builder.p_host = hostPart;
        }
      }

      if (!hostPart.startsWith('[') && builder.p_host.includes(':')) { throw new Error('Invalid authority'); }
      builder.host(builder.p_host);

      if (portStr.length > 0) {
        // 端口必须是纯数字且在 1..65535（对齐 OkHttp Builder.port 语义）
        for (let i: number = 0; i < portStr.length; i++) {
          const c: number = portStr.charCodeAt(i);
          if (c < 48 || c > 57) {
            throw new Error('Invalid port: ' + portStr);
          }
        }
        const parsedPort: number = parseInt(portStr, 10);
        if (parsedPort < 1 || parsedPort > 65535) {
          throw new Error('Invalid port: ' + portStr);
        }
        builder.p_port = parsedPort;
      }
    }

    // WHATWG 禁止的 host 字符：空白与 URL 分隔符出现即拒绝（不做 IDNA/punycode 转换）
    private static validateHost(host: string): void {
      for (let i: number = 0; i < host.length; i++) {
        const code: number = host.charCodeAt(i);
        if (code <= 0x20 || code === 0x7F) {
          throw new Error('Invalid host: ' + host);
        }
        const c: string = host[i];
        if (c === '<' || c === '>' || c === '"' || c === '|' || c === '^' || c === '`' || c === '{' || c === '}') {
          throw new Error('Invalid host: ' + host);
        }
      }
    }

    private static findOf(url: string, chars: string, start: number): number {
      for (let i: number = start; i < url.length; i++) {
        const c: string = url[i];
        for (let j: number = 0; j < chars.length; j++) {
          if (c === chars[j]) {
            return i;
          }
        }
      }
      return url.length;
    }
}
