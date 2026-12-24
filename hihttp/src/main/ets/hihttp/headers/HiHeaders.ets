import { HiHeadersBuilder } from './HiHeadersBuilder';

export class HiHeaders {
  private readonly namesAndValues: string[];

  constructor(namesAndValues: string[]) {
    this.namesAndValues = namesAndValues.slice();
  }

  get size(): number {
    return this.namesAndValues.length / 2;
  }

  name(index: number): string {
    if (!Number.isInteger(index) || index < 0 || index >= this.size) { throw new Error('Index out of bounds: ' + index); }
    return this.namesAndValues[index * 2];
  }

  value(index: number): string {
    if (!Number.isInteger(index) || index < 0 || index >= this.size) { throw new Error('Index out of bounds: ' + index); }
    return this.namesAndValues[index * 2 + 1];
  }

  get(name: string): string | undefined {
    const lowerName: string = name.toLowerCase();
    for (let i: number = this.size - 1; i >= 0; i--) {
      // addLenient 存入的名称不做小写归一，查询时必须对存储名再小写一次
      if (this.namesAndValues[i * 2].toLowerCase() === lowerName) {
        return this.namesAndValues[i * 2 + 1];
      }
    }
    return undefined;
  }

  getOrEmpty(name: string): string {
    const val: string | undefined = this.get(name);
    if (val !== undefined) {
      return val;
    }
    return '';
  }

  values(name: string): string[] {
    const result: string[] = [];
    const lowerName: string = name.toLowerCase();
    for (let i: number = 0; i < this.size; i++) {
      if (this.namesAndValues[i * 2].toLowerCase() === lowerName) {
        result.push(this.namesAndValues[i * 2 + 1]);
      }
    }
    return result;
  }

  getDate(name: string): number | undefined {
    const value: string | undefined = this.get(name);
    if (value === undefined || !/[a-z]{3}/i.test(value) || !/[0-9]{1,2}:[0-9]{2}:[0-9]{2}/.test(value)) {
      return undefined;
    }
    const parsed: number = Date.parse(value);
    return isNaN(parsed) ? undefined : parsed;
  }

  getInstant(name: string): number | undefined {
    return this.getDate(name);
  }

  forEach(callback: (name: string, value: string, index: number) => void): void {
    for (let i: number = 0; i < this.size; i++) {
      callback(this.namesAndValues[i * 2], this.namesAndValues[i * 2 + 1], i);
    }
  }

  names(): string[] {
    const result: string[] = [];
    const seen: string[] = [];
    for (let i: number = 0; i < this.size; i++) {
      const name: string = this.namesAndValues[i * 2];
      if (seen.indexOf(name.toLowerCase()) === -1) {
        seen.push(name.toLowerCase());
        result.push(name);
      }
    }
    return result.sort((a: string, b: string): number => a.toLowerCase() < b.toLowerCase() ? -1 : 1);
  }

  newBuilder(): HiHeadersBuilder {
    const builder: HiHeadersBuilder = new HiHeadersBuilder();
    for (let i: number = 0; i < this.size; i++) {
      builder.addLenient(this.namesAndValues[i * 2], this.namesAndValues[i * 2 + 1]);
    }
    return builder;
  }

  byteCount(): number {
    let count: number = this.size * 4;
    for (const text of this.namesAndValues) { count += text.length; }
    return count;
  }

  toMultimap(): Map<string, string[]> {
    const result: Map<string, string[]> = new Map<string, string[]>();
    for (const name of this.names()) { result.set(name.toLowerCase(), this.values(name)); }
    return result;
  }

  toString(): string {
    let result: string = '';
    for (let i: number = 0; i < this.size; i++) {
      const name: string = this.name(i);
      const sensitive: boolean = ['authorization', 'cookie', 'proxy-authorization', 'set-cookie'].indexOf(name.toLowerCase()) !== -1;
      result += name + ': ' + (sensitive ? '██' : this.value(i)) + '\n';
    }
    return result;
  }

  equals(other: HiHeaders): boolean {
    if (this.size !== other.size) {
      return false;
    }
    for (let i: number = 0; i < this.namesAndValues.length; i++) {
      if (this.namesAndValues[i] !== other.namesAndValues[i]) {
        return false;
      }
    }
    return true;
  }

  hashCode(): number {
    let h: number = 1;
    for (const entry of this.namesAndValues) {
      let elementHash: number = 0;
      for (let j: number = 0; j < entry.length; j++) {
        elementHash = (31 * elementHash + entry.charCodeAt(j)) | 0;
      }
      h = (31 * h + elementHash) | 0;
    }
    return h;
  }

  static of(namesAndValues: string[] | Map<string, string>): HiHeaders {
    if (namesAndValues instanceof Map) {
      const fromMap: HiHeadersBuilder = new HiHeadersBuilder();
      namesAndValues.forEach((value: string, name: string): void => { fromMap.add(name.trim(), value.trim()); });
      return fromMap.build();
    }
    if (namesAndValues.length % 2 !== 0) {
      throw new Error('namesAndValues length must be even');
    }
    const builder: HiHeadersBuilder = new HiHeadersBuilder();
    for (let i: number = 0; i < namesAndValues.length; i += 2) {
      builder.add(namesAndValues[i].trim(), namesAndValues[i + 1].trim());
    }
    return builder.build();
  }
}
