import { HiHeaders } from './HiHeaders';

export class HiHeadersBuilder {
  private readonly namesAndValues: string[] = [];

  add(name: string, input: string | Date): HiHeadersBuilder {
    const value: string = input instanceof Date ? input.toUTCString() : input;
    HiHeadersBuilder.check(name, value);
    return this.addLenient(name, value);
  }

  private static check(name: string, value?: string): void {
    if (name.length === 0 || /[^!-~]/.test(name)) { throw new Error('Invalid header name'); }
    if (value !== undefined && /[^	 -~]/.test(value)) { throw new Error('Invalid header value for ' + name); }
  }

  addUnsafeNonAscii(name: string, value: string): HiHeadersBuilder {
    HiHeadersBuilder.check(name);
    return this.addLenient(name, value);
  }

  addLenient(name: string, value: string): HiHeadersBuilder {
    this.namesAndValues.push(name);
    this.namesAndValues.push(value.trim());
    return this;
  }

  addAll(headers: HiHeaders): HiHeadersBuilder {
    for (let i: number = 0; i < headers.size; i++) {
      this.addLenient(headers.name(i), headers.value(i));
    }
    return this;
  }

  addLine(line: string): HiHeadersBuilder {
    const colonIdx: number = line.indexOf(':');
    if (colonIdx === -1) {
      throw new Error('Unexpected header line: ' + line);
    }
    const name: string = line.substring(0, colonIdx).trim();
    const value: string = line.substring(colonIdx + 1);
    return this.add(name, value);
  }

  set(name: string, input: string | Date): HiHeadersBuilder {
    const value: string = input instanceof Date ? input.toUTCString() : input;
    HiHeadersBuilder.check(name, value);
    this.removeAll(name);
    return this.addLenient(name, value);
  }

  removeAll(name: string): HiHeadersBuilder {
    const lowerName: string = name.toLowerCase();
    const kept: string[] = [];
    let i: number = 0;
    while (i < this.namesAndValues.length) {
      if (this.namesAndValues[i].toLowerCase() === lowerName) {
        i += 2;
      } else {
        kept.push(this.namesAndValues[i]);
        kept.push(this.namesAndValues[i + 1]);
        i += 2;
      }
    }
    this.namesAndValues.length = 0;
    for (let j: number = 0; j < kept.length; j++) {
      this.namesAndValues.push(kept[j]);
    }
    return this;
  }

  get(name: string): string | undefined {
    const lowerName: string = name.toLowerCase();
    for (let i: number = this.namesAndValues.length - 2; i >= 0; i -= 2) {
      if (this.namesAndValues[i].toLowerCase() === lowerName) {
        return this.namesAndValues[i + 1];
      }
    }
    return undefined;
  }

  build(): HiHeaders {
    return new HiHeaders(this.namesAndValues.slice());
  }
}
