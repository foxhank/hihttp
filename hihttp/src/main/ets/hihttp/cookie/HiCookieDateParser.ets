export class HiCookieDateParser {
  static parse(input: string): number {
    let pos: number = 0;
    let timePart: string = '';
    let dayOfMonth: number = -1;
    let month: number = -1;
    let year: number = -1;

    const parts: string[] = HiCookieDateTokenizer.tokenize(input);

    for (let i: number = 0; i < parts.length; i++) {
      const part: string = parts[i];
      if (part.length === 0) {
        continue;
      }

      if (part.indexOf(':') !== -1) {
        timePart = part;
        continue;
      }

      if (dayOfMonth === -1) {
        const parsed: number = HiCookieDateParser.parseDayOfMonth(part);
        if (parsed !== -1) {
          dayOfMonth = parsed;
          continue;
        }
      }

      if (month === -1) {
        const parsed: number = HiCookieDateParser.parseMonth(part);
        if (parsed !== -1) {
          month = parsed;
          continue;
        }
      }

      if (year === -1) {
        const parsed: number = HiCookieDateParser.parseYear(part);
        if (parsed !== -1) {
          year = parsed;
          continue;
        }
      }
    }

    if (dayOfMonth < 1 || dayOfMonth > 31) {
      return -1;
    }
    if (month === -1) {
      return -1;
    }
    if (year === -1) {
      return -1;
    }

    if (year >= 70 && year <= 99) {
      year += 1900;
    } else if (year >= 0 && year <= 69) {
      year += 2000;
    }

    // RFC 6265 5.1.1：年份超出 1601..9999 视为解析失败
    if (year < 1601 || year > 9999) {
      return -1;
    }

    let hour: number = 0;
    let minute: number = 0;
    let second: number = 0;

    if (timePart.length > 0) {
      const timeParts: string[] = timePart.split(':');
      if (timeParts.length >= 1) {
        hour = HiCookieDateParser.parseIntSafe(timeParts[0]);
      }
      if (timeParts.length >= 2) {
        minute = HiCookieDateParser.parseIntSafe(timeParts[1]);
      }
      if (timeParts.length >= 3) {
        second = HiCookieDateParser.parseIntSafe(timeParts[2]);
      }
    }

    if (!/^[0-9]{1,2}:[0-9]{1,2}:[0-9]{1,2}$/.test(timePart) ||
      hour > 23 || minute > 59 || second > 59) { return -1; }
    const timestamp: number = Date.UTC(year, month, dayOfMonth, hour, minute, second);
    return new Date(timestamp).getUTCDate() === dayOfMonth ? timestamp : -1;
  }

  private static parseDayOfMonth(input: string): number {
    const result: number = HiCookieDateParser.parseIntSafe(input);
    if (result >= 1 && result <= 31) {
      return result;
    }
    return -1;
  }

  private static parseMonth(input: string): number {
    const lower: string = input.toLowerCase();
    if (lower.startsWith('jan')) {
      return 0;
    }
    if (lower.startsWith('feb')) {
      return 1;
    }
    if (lower.startsWith('mar')) {
      return 2;
    }
    if (lower.startsWith('apr')) {
      return 3;
    }
    if (lower.startsWith('may')) {
      return 4;
    }
    if (lower.startsWith('jun')) {
      return 5;
    }
    if (lower.startsWith('jul')) {
      return 6;
    }
    if (lower.startsWith('aug')) {
      return 7;
    }
    if (lower.startsWith('sep')) {
      return 8;
    }
    if (lower.startsWith('oct')) {
      return 9;
    }
    if (lower.startsWith('nov')) {
      return 10;
    }
    if (lower.startsWith('dec')) {
      return 11;
    }
    return -1;
  }

  private static parseYear(input: string): number {
    const result: number = HiCookieDateParser.parseIntSafe(input);
    if (result >= 0) {
      return result;
    }
    return -1;
  }

  private static parseIntSafe(input: string): number {
    let result: number = 0;
    for (let i: number = 0; i < input.length; i++) {
      const c: string = input[i];
      const code: number = c.charCodeAt(0);
      if (code >= 48 && code <= 57) {
        result = result * 10 + (code - 48);
      } else {
        return -1;
      }
    }
    return result;
  }
}

class HiCookieDateTokenizer {
  // RFC 6265 5.1.1：字母数字以外的字符都是分隔符，'-' 等连字符自然拆分
  // RFC1036 日期（06-Nov-94），':' 保留给时间部分（08:49:37）
  static tokenize(input: string): string[] {
    const result: string[] = [];
    let current: string = '';
    for (let i: number = 0; i < input.length; i++) {
      const c: string = input[i];
      const code: number = c.charCodeAt(0);
      const isDigit: boolean = code >= 48 && code <= 57;
      const isLetter: boolean = (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
      if (isDigit || isLetter || c === ':') {
        current += c;
      } else if (current.length > 0) {
        result.push(current);
        current = '';
      }
    }
    if (current.length > 0) {
      result.push(current);
    }
    return result;
  }
}
