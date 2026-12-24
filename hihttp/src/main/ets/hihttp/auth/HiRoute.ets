import { HiUrl } from '../url/HiUrl';

export class HiRoute {
  readonly url: HiUrl;
  readonly proxy: string;
  readonly scheme: string;

  constructor(url: HiUrl, proxy: string, scheme: string) {
    this.url = url;
    this.proxy = proxy;
    this.scheme = scheme;
  }

  equals(other: HiRoute): boolean {
    return this.url.toString() === other.url.toString() && this.proxy === other.proxy && this.scheme === other.scheme;
  }

  hashCode(): number {
    let h: number = 17;
    const urlStr: string = this.url.toString();
    for (let i: number = 0; i < urlStr.length; i++) {
      h = 31 * h + urlStr.charCodeAt(i);
    }
    for (let i: number = 0; i < this.proxy.length; i++) {
      h = 31 * h + this.proxy.charCodeAt(i);
    }
    for (let i: number = 0; i < this.scheme.length; i++) {
      h = 31 * h + this.scheme.charCodeAt(i);
    }
    return h;
  }

  toString(): string {
    if (this.proxy.length > 0) {
      return this.scheme + ' ' + this.url.host + ':' + this.url.effectivePort + ' @ ' + this.proxy;
    }
    return this.scheme + ' ' + this.url.host + ':' + this.url.effectivePort;
  }
}
