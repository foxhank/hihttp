import { HiCookie } from './HiCookie';
import { HiSameSite } from './HiSameSite';

// 制表/换行序列化格式的防注入：字符串字段剥离分隔符字符，
// 数值字段 NaN 防护，避免损坏的持久化数据产生错位或"永不过期"的 cookie
function sanitizeField(value: string): string {
  return value.replace(/[\t\r\n]/g, '');
}

export class HiCookieSerializer {
  static serialize(cookie: HiCookie): string {
    const parts: string[] = [];
    parts.push(sanitizeField(cookie.name));
    parts.push(sanitizeField(cookie.value));
    parts.push(cookie.expiresAt.toString());
    parts.push(sanitizeField(cookie.domain));
    parts.push(sanitizeField(cookie.path));
    parts.push(cookie.secure ? '1' : '0');
    parts.push(cookie.httpOnly ? '1' : '0');
    parts.push(cookie.hostOnly ? '1' : '0');
    parts.push(cookie.persistent ? '1' : '0');
    parts.push(sanitizeField(cookie.sameSite));
    parts.push(sanitizeField(cookie.partitionKey));
    parts.push(cookie.creationTime.toString());
    parts.push(cookie.lastAccessTime.toString());
    return parts.join('\t');
  }

  static deserialize(line: string): HiCookie | undefined {
    const parts: string[] = line.split('\t');
    if (parts.length < 9) {
      return undefined;
    }

    const name: string = parts[0];
    const value: string = parts[1];
    const expiresAt: number = parseInt(parts[2], 10);
    if (isNaN(expiresAt)) {
      return undefined;
    }
    const domain: string = parts[3];
    const path: string = parts[4];
    const secure: boolean = parts[5] === '1';
    const httpOnly: boolean = parts[6] === '1';
    const hostOnly: boolean = parts[7] === '1';
    const persistent: boolean = parts[8] === '1';
    let sameSite: HiSameSite = HiSameSite.UNSPECIFIED;
    if (parts.length > 9 && parts[9].length > 0) {
      sameSite = HiCookieSerializer.parseSameSite(parts[9]);
    }
    let partitionKey: string = '';
    if (parts.length > 10) {
      partitionKey = parts[10];
    }
    let creationTime: number = 0;
    if (parts.length > 11) {
      const parsedCreation: number = parseInt(parts[11], 10);
      if (!isNaN(parsedCreation)) {
        creationTime = parsedCreation;
      }
    }
    let lastAccessTime: number = 0;
    if (parts.length > 12) {
      const parsedAccess: number = parseInt(parts[12], 10);
      if (!isNaN(parsedAccess)) {
        lastAccessTime = parsedAccess;
      }
    }

    return new HiCookie(
      name, value, expiresAt, domain, path,
      secure, httpOnly, hostOnly, persistent,
      sameSite, partitionKey, creationTime, lastAccessTime
    );
  }

  static serializeAll(cookies: HiCookie[]): string {
    const lines: string[] = [];
    for (let i: number = 0; i < cookies.length; i++) {
      lines.push(HiCookieSerializer.serialize(cookies[i]));
    }
    return lines.join('\n');
  }

  static deserializeAll(data: string): HiCookie[] {
    if (data.length === 0) {
      return [];
    }
    const lines: string[] = data.split('\n');
    const result: HiCookie[] = [];
    for (let i: number = 0; i < lines.length; i++) {
      const cookie: HiCookie | undefined = HiCookieSerializer.deserialize(lines[i]);
      if (cookie !== undefined) {
        result.push(cookie);
      }
    }
    return result;
  }

  private static parseSameSite(value: string): HiSameSite {
    if (value === 'Strict') {
      return HiSameSite.STRICT;
    }
    if (value === 'Lax') {
      return HiSameSite.LAX;
    }
    if (value === 'None') {
      return HiSameSite.NONE;
    }
    return HiSameSite.UNSPECIFIED;
  }
}
