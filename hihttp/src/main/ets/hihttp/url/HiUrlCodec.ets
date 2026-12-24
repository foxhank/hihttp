export class HiUrlCodec {
  private static readonly DEFAULT_SAFE: string = '-._~:/?#[]@!$&' + "'()*+,;=";

  // '+ -> 空格' 是 application/x-www-form-urlencoded 规则，仅适用于读取查询参数值
  static percentDecode(encoded: string): string {
    return HiUrlCodec.decode(encoded, true);
  }

  // URL 组件规范化用：'+' 原样保留（对齐 OkHttp parse 行为）
  static percentDecodeStrict(encoded: string): string {
    return HiUrlCodec.decode(encoded, false);
  }

  private static decode(encoded: string, plusToSpace: boolean): string {
    const collected: number[] = [];
    let i: number = 0;
    while (i < encoded.length) {
      const c: string = encoded[i];
      if (c === '%' && i + 2 < encoded.length) {
        const hex: string = encoded.substring(i + 1, i + 3);
        const code: number = HiUrlCodec.hexToInt(hex);
        if (code !== -1) {
          collected.push(code);
          i += 3;
          continue;
        }
      }
      if (c === '+' && plusToSpace) {
        collected.push(0x20);
      } else {
        const code: number = encoded.codePointAt(i) ?? 65533;
        if (code > 65535) { i++; }
        if (code < 0x80) {
          collected.push(code);
        } else {
          const utf8: number[] = HiUrlCodec.utf8Encode(code);
          for (let b: number = 0; b < utf8.length; b++) {
            collected.push(utf8[b]);
          }
        }
      }
      i++;
    }
    const bytes: Uint8Array = new Uint8Array(collected.length);
    for (let j: number = 0; j < collected.length; j++) {
      bytes[j] = collected[j];
    }
    return HiUrlCodec.utf8BytesToString(bytes);
  }

  static utf8BytesToString(bytes: Uint8Array): string {
    let result: string = '';
    let i: number = 0;
    while (i < bytes.length) {
      const b: number = bytes[i];
      i++;
      let codePoint: number = b;
      if (b >= 128) {
        const extra: number = b >= 194 && b <= 223 ? 1 : b >= 224 && b <= 239 ? 2 : b >= 240 && b <= 244 ? 3 : 0;
        codePoint = extra === 0 ? 65533 : b & (127 >> (extra + 1));
        for (let j: number = 0; j < extra; j++) {
          const next: number = bytes[i];
          if (i >= bytes.length || (next & 192) !== 128 ||
            (j === 0 && ((b === 224 && next < 160) || (b === 240 && next < 144) || (b === 244 && next > 143)))) {
            codePoint = 65533;
            break;
          }
          codePoint = (codePoint << 6) | (next & 63);
          i++;
        }
        if (codePoint >= 55296 && codePoint <= 57343) { codePoint = 65533; }
      }
      if (codePoint > 0xFFFF) {
        const v: number = codePoint - 0x10000;
        result += String.fromCharCode(0xD800 + (v >> 10));
        result += String.fromCharCode(0xDC00 + (v & 0x3FF));
      } else {
        result += String.fromCharCode(codePoint);
      }
    }
    return result;
  }

  static percentEncode(decoded: string, additionalSafeChars: string[]): string {
    let result: string = '';
    for (let k: number = 0; k < decoded.length; k++) {
      const ch: string = decoded[k];
      if (HiUrlCodec.isSafe(ch, additionalSafeChars)) {
        result += ch;
      } else {
        const code: number = decoded.codePointAt(k) ?? 65533;
        if (code > 65535) { k++; }
        if (code < 128) {
          result += '%';
          result += HiUrlCodec.intToHex(code);
        } else {
          const bytes: number[] = HiUrlCodec.utf8Encode(code);
          for (let b: number = 0; b < bytes.length; b++) {
            result += '%';
            result += HiUrlCodec.intToHex(bytes[b]);
          }
        }
      }
    }
    return result;
  }

  private static isSafe(ch: string, additionalSafeChars: string[]): boolean {
    // RFC 3986 unreserved: ALPHA / DIGIT / '-' / '.' / '_' / '~' 永远不编码
    const code: number = ch.charCodeAt(0);
    if ((code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122)) {
      return true;
    }
    for (let i: number = 0; i < HiUrlCodec.DEFAULT_SAFE.length; i++) {
      if (HiUrlCodec.DEFAULT_SAFE[i] === ch) {
        return true;
      }
    }
    for (let j: number = 0; j < additionalSafeChars.length; j++) {
      if (additionalSafeChars[j] === ch) {
        return true;
      }
    }
    return false;
  }

  static hexToInt(hex: string): number {
    const high: number = HiUrlCodec.hexCharToInt(hex[0]);
    const low: number = HiUrlCodec.hexCharToInt(hex[1]);
    if (high === -1 || low === -1) {
      return -1;
    }
    return (high << 4) | low;
  }

  static hexCharToInt(c: string): number {
    const code: number = c.charCodeAt(0);
    if (code >= 48 && code <= 57) {
      return code - 48;
    }
    if (code >= 65 && code <= 70) {
      return code - 65 + 10;
    }
    if (code >= 97 && code <= 102) {
      return code - 97 + 10;
    }
    return -1;
  }

  static intToHex(value: number): string {
    const high: number = (value >> 4) & 0x0F;
    const low: number = value & 0x0F;
    const hexChars: string = '0123456789ABCDEF';
    return hexChars[high] + hexChars[low];
  }

  static utf8Encode(codePoint: number): number[] {
    if (codePoint < 0x80) {
      return [codePoint];
    }
    if (codePoint < 0x800) {
      return [
        0xC0 | (codePoint >> 6),
        0x80 | (codePoint & 0x3F)
      ];
    }
    if (codePoint < 0x10000) {
      return [
        0xE0 | (codePoint >> 12),
        0x80 | ((codePoint >> 6) & 0x3F),
        0x80 | (codePoint & 0x3F)
      ];
    }
    return [
      0xF0 | (codePoint >> 18),
      0x80 | ((codePoint >> 12) & 0x3F),
      0x80 | ((codePoint >> 6) & 0x3F),
      0x80 | (codePoint & 0x3F)
    ];
  }

  // URL 组件规范化：已是合法 %-转义的部分原样保留（统一大写十六进制），
  // 其余字符按安全集转义。先解码再重编码会把 %26 变成裸 '&' 破坏查询结构，不可用
  static canonicalize(input: string, additionalSafeChars: string[]): string {
    let result: string = '';
    let i: number = 0;
    while (i < input.length) {
      const c: string = input[i];
      if (c === '%' && i + 2 < input.length && HiUrlCodec.hexCharToInt(input[i + 1]) !== -1
        && HiUrlCodec.hexCharToInt(input[i + 2]) !== -1) {
        // 保留既有转义序列（大写规范化）
        result += '%' + input[i + 1].toUpperCase() + input[i + 2].toUpperCase();
        i += 3;
        continue;
      }
      if (HiUrlCodec.isSafe(c, additionalSafeChars)) {
        result += c;
      } else {
        const code: number = input.codePointAt(i) ?? 65533;
        if (code > 65535) { i++; }
        if (code < 0x80) {
          result += '%' + HiUrlCodec.intToHex(code);
        } else {
          const bytes: number[] = HiUrlCodec.utf8Encode(code);
          for (let b: number = 0; b < bytes.length; b++) {
            result += '%' + HiUrlCodec.intToHex(bytes[b]);
          }
        }
      }
      i++;
    }
    return result;
  }

  // 组件级转义：仅 RFC 3986 unreserved + 显式给定 safe 集不转义。
  // 与 canonicalize/percentEncode 的 DEFAULT_SAFE 语义不同，用于 userinfo/fragment
  // 等对分隔符敏感的组件（如 username 中的 ':'、fragment 中的 '#' 必须编码）
  static percentEncodeWithSafe(decoded: string, safeChars: string): string {
    let result: string = '';
    for (let k: number = 0; k < decoded.length; k++) {
      const ch: string = decoded[k];
      const code: number = ch.charCodeAt(0);
      const isAlnum: boolean = (code >= 48 && code <= 57) || (code >= 65 && code <= 90)
        || (code >= 97 && code <= 122);
      let isSafe: boolean = isAlnum || ch === '-' || ch === '.' || ch === '_' || ch === '~';
      if (!isSafe) {
        for (let i: number = 0; i < safeChars.length; i++) {
          if (safeChars[i] === ch) {
            isSafe = true;
            break;
          }
        }
      }
      if (isSafe) {
        result += ch;
      } else if (code < 0x80) {
        result += '%' + HiUrlCodec.intToHex(code);
      } else {
        const bytes: number[] = HiUrlCodec.utf8Encode(code);
        for (let b: number = 0; b < bytes.length; b++) {
          result += '%' + HiUrlCodec.intToHex(bytes[b]);
        }
      }
    }
    return result;
  }

  static encodeComponent(input: string, encodeSet: string, encoded: boolean, form: boolean = false): string {
    let result: string = '';
    for (const ch of input) {
      const code: number = ch.charCodeAt(0);
      if (encoded && (ch === '\t' || ch === '\n' || ch === '\r' || ch === '\f')) { continue; }
      if (form && ch === ' ') { result += '+'; continue; }
      if ((encoded && ch === '%') || (encoded && form && ch === '+')) { result += ch; continue; }
      if (code >= 32 && code < 127 && ch !== '%' && encodeSet.indexOf(ch) === -1) { result += ch; continue; }
      const bytes: Uint8Array = HiUrlCodec.utf8BytesOf(ch);
      for (let i: number = 0; i < bytes.length; i++) { result += '%' + HiUrlCodec.intToHex(bytes[i]); }
    }
    return result;
  }

  static userInfo(value: string, encoded: boolean): string {
    return HiUrlCodec.encodeComponent(value, " \"':;<=>@[]^`{}|/\\?#", encoded);
  }

  static wholeQuery(value: string, encoded: boolean): string {
    return HiUrlCodec.encodeComponent(value, encoded ? " \"'<>#" : " \"'<>#+", encoded);
  }

  static fragment(value: string, encoded: boolean): string {
    let result: string = '';
    for (const ch of value) {
      const cp: number = ch.charCodeAt(0);
      if (encoded && (cp === 9 || cp === 10 || cp === 12 || cp === 13)) { continue; }
      result += cp < 32 || cp === 127 || (!encoded && ch === '%') ? '%' + HiUrlCodec.intToHex(cp) : ch;
    }
    return result;
  }

  static queryComponent(input: string, encoded: boolean): string {
    const set: string = encoded ? " \"'<>#&=" : " !\"#$&'()+,/:;<=>?@[]\\^`{|}~";
    return HiUrlCodec.encodeComponent(input, set, encoded);
  }

  static formPercentEncode(input: string, encoded: boolean = false): string {
    return HiUrlCodec.encodeComponent(input, " !\"#$&'()+,/:;<=>?@[\\]^" + String.fromCharCode(96) + "{|}~", encoded, true);
  }

  static pathSegment(input: string, encoded: boolean): string {
    return HiUrlCodec.encodeComponent(input, ' "<>^' + String.fromCharCode(96) + '{}|/\\?#', encoded);
  }

  static utf8BytesOf(content: string): Uint8Array {
    const out: number[] = [];
    let i: number = 0;
    while (i < content.length) {
      const code: number = content.charCodeAt(i);
      if (code >= 0xD800 && code <= 0xDBFF && i + 1 < content.length) {
        const low: number = content.charCodeAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          const cp: number = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00);
          out.push(0xF0 | (cp >> 18));
          out.push(0x80 | ((cp >> 12) & 0x3F));
          out.push(0x80 | ((cp >> 6) & 0x3F));
          out.push(0x80 | (cp & 0x3F));
          i += 2;
          continue;
        }
      }
      if (code >= 0xD800 && code <= 0xDFFF) { out.push(63); i++; continue; }
      if (code < 0x80) {
        out.push(code);
      } else if (code < 0x800) {
        out.push(0xC0 | (code >> 6));
        out.push(0x80 | (code & 0x3F));
      } else {
        out.push(0xE0 | (code >> 12));
        out.push(0x80 | ((code >> 6) & 0x3F));
        out.push(0x80 | (code & 0x3F));
      }
      i += 1;
    }
    const result: Uint8Array = new Uint8Array(out.length);
    for (let j: number = 0; j < out.length; j++) {
      result[j] = out[j];
    }
    return result;
  }
}
