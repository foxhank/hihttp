export class HiMediaType {
  readonly type: string = '';
  readonly subtype: string = '';
  readonly charset: string = '';
  private readonly parameterNames: string[] = [];
  private readonly parameterValues: string[] = [];

  // 常量改为惰性 getter：静态字段初始化器会在模块加载时立即求值，
  // 此时同文件的 HiMediaTypeParser 尚未初始化，会抛 ReferenceError（真机实测）。
  // getter 把求值推迟到首次访问（运行时），并缓存保证与常量语义一致（同一实例）。
  private static constantCache: Map<string, HiMediaType> | undefined = undefined;

  static get OCTET_STREAM(): HiMediaType { return HiMediaType.constantOf('application/octet-stream'); }
  static get TEXT_PLAIN(): HiMediaType { return HiMediaType.constantOf('text/plain'); }
  static get TEXT_HTML(): HiMediaType { return HiMediaType.constantOf('text/html'); }
  static get TEXT_XML(): HiMediaType { return HiMediaType.constantOf('text/xml'); }
  static get APPLICATION_JSON(): HiMediaType { return HiMediaType.constantOf('application/json'); }
  static get FORM_URL_ENCODED(): HiMediaType { return HiMediaType.constantOf('application/x-www-form-urlencoded'); }
  static get MULTIPART_FORM_DATA(): HiMediaType { return HiMediaType.constantOf('multipart/form-data'); }
  static get MULTIPART_MIXED(): HiMediaType { return HiMediaType.constantOf('multipart/mixed'); }
  static get MULTIPART_ALTERNATIVE(): HiMediaType { return HiMediaType.constantOf('multipart/alternative'); }
  static get IMAGE_PNG(): HiMediaType { return HiMediaType.constantOf('image/png'); }
  static get IMAGE_JPEG(): HiMediaType { return HiMediaType.constantOf('image/jpeg'); }
  static get IMAGE_GIF(): HiMediaType { return HiMediaType.constantOf('image/gif'); }
  static get IMAGE_WEBP(): HiMediaType { return HiMediaType.constantOf('image/webp'); }

  static get(mediaType: string): HiMediaType {
    return HiMediaTypeParser.parse(mediaType);
  }

  static parse(input: string): HiMediaType | undefined {
    try { return HiMediaType.get(input); } catch { return undefined; }
  }

  private static constantOf(mediaType: string): HiMediaType {
    if (HiMediaType.constantCache === undefined) {
      HiMediaType.constantCache = new Map<string, HiMediaType>();
    }
    const cached: HiMediaType | undefined = HiMediaType.constantCache.get(mediaType);
    if (cached !== undefined) {
      return cached;
    }
    const parsed: HiMediaType = HiMediaTypeParser.parse(mediaType);
    HiMediaType.constantCache.set(mediaType, parsed);
    return parsed;
  }

  private readonly original: string | undefined;

  constructor(type: string, subtype: string, charset: string,
    parameterNames: string[], parameterValues: string[], original?: string) {
    this.original = original;
    this.type = type;
    this.subtype = subtype;
    this.charset = charset;
    this.parameterNames = parameterNames;
    this.parameterValues = parameterValues;
  }

  get mediaType(): string {
    return this.type + '/' + this.subtype;
  }

  parameter(name: string): string | undefined {
    const lowerName: string = name.toLowerCase();
    for (let i: number = 0; i < this.parameterNames.length; i++) {
      if (this.parameterNames[i] === lowerName) {
        return this.parameterValues[i];
      }
    }
    return undefined;
  }

  withParameter(name: string, value: string): HiMediaType {
    const names: string[] = [];
    const values: string[] = [];
    let replaced: boolean = false;
    const lowerName: string = name.toLowerCase();
    for (let i: number = 0; i < this.parameterNames.length; i++) {
      if (this.parameterNames[i] === lowerName) {
        names.push(lowerName);
        values.push(value);
        replaced = true;
      } else {
        names.push(this.parameterNames[i]);
        values.push(this.parameterValues[i]);
      }
    }
    if (!replaced) {
      names.push(lowerName);
      values.push(value);
    }
    const cs: string = lowerName === 'charset' ? value : this.charset;
    return new HiMediaType(this.type, this.subtype, cs, names, values);
  }

  withCharset(charset: string): HiMediaType {
    return this.withParameter('charset', charset);
  }

  withoutCharset(): HiMediaType {
    const names: string[] = [];
    const values: string[] = [];
    for (let i: number = 0; i < this.parameterNames.length; i++) {
      if (this.parameterNames[i] !== 'charset') {
        names.push(this.parameterNames[i]);
        values.push(this.parameterValues[i]);
      }
    }
    return new HiMediaType(this.type, this.subtype, '', names, values);
  }

  toString(): string {
    if (this.original !== undefined) { return this.original; }
    let result: string = this.mediaType;
    for (let i: number = 0; i < this.parameterNames.length; i++) {
      result += '; ';
      result += this.parameterNames[i];
      result += '=';
      if (HiMediaType.needsQuoting(this.parameterValues[i])) {
        // 引号值内的反斜杠与引号需转义，否则产出的头无法回读
        result += '"';
        result += this.parameterValues[i].replace(/\\/g, '\\\\').replace(/"/g, '\\"');
        result += '"';
      } else {
        result += this.parameterValues[i];
      }
    }
    return result;
  }

  equals(other: HiMediaType): boolean {
    return this.toString() === other.toString();
  }

  private static needsQuoting(value: string): boolean {
    for (let i: number = 0; i < value.length; i++) {
      const c: string = value[i];
      const code: number = c.charCodeAt(0);
      if (code <= 32 || code >= 127 || c === '\\' || c === '"') {
        return true;
      }
    }
    return false;
  }
}

class HiMediaTypeParser {
  static parse(input: string): HiMediaType {
    const head: RegExpExecArray | null = /^([a-zA-Z0-9!#$%&'*+.^_\x60{|}~-]+)\/([a-zA-Z0-9!#$%&'*+.^_\x60{|}~-]+)/.exec(input);
    if (head === null) { throw new Error('Invalid media type: ' + input); }
    const names: string[] = [];
    const values: string[] = [];
    const param: RegExp = /;[ \t\n\r\f\v]*(?:([a-zA-Z0-9!#$%&'*+.^_\x60{|}~-]+)=(?:([a-zA-Z0-9!#$%&'*+.^_\x60{|}~-]+)|"([^"]*)"))?/y;
    let pos: number = head[0].length;
    while (pos < input.length) {
      param.lastIndex = pos;
      const match: RegExpExecArray | null = param.exec(input);
      if (match === null) { throw new Error('Invalid media type parameter: ' + input); }
      pos = param.lastIndex;
      if (match[1] === undefined) { continue; }
      let value: string = match[2] === undefined ? match[3] : match[2];
      if (match[2] !== undefined && value.length > 2 && value.startsWith("'") && value.endsWith("'")) {
        value = value.substring(1, value.length - 1);
      }
      names.push(match[1].toLowerCase());
      values.push(value);
    }
    const index: number = names.indexOf('charset');
    return new HiMediaType(head[1].toLowerCase(), head[2].toLowerCase(),
      index < 0 ? '' : values[index], names, values, input);
  }
}
