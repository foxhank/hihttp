import { rcp } from '@kit.RemoteCommunicationKit';
import { HiUrl } from '../url/HiUrl';

class PinRule {
  readonly host: string;
  readonly wildcard: number;
  readonly hash: string;
  constructor(host: string, wildcard: number, hash: string) {
    this.host = host;
    this.wildcard = wildcard;
    this.hash = hash;
  }

  matches(host: string): boolean {
    if (this.host === host) { return this.wildcard !== 1; }
    if (this.wildcard === 0 || !host.endsWith('.' + this.host)) { return false; }
    return this.wildcard === 2 || host.substring(0, host.length - this.host.length - 1).indexOf('.') === -1;
  }
}

export class HiCertificatePinnerBuilder {
  private readonly rules: PinRule[] = [];

  add(pattern: string, ...pins: string[]): HiCertificatePinnerBuilder {
    const wildcard: number = pattern.startsWith('**.') ? 2 : pattern.startsWith('*.') ? 1 : 0;
    const raw: string = pattern.substring(wildcard === 2 ? 3 : wildcard === 1 ? 2 : 0);
    if (raw.includes('*') || raw.length === 0) { throw new Error('Invalid pin host pattern'); }
    const host = HiUrl.builder().scheme('https').host(raw).build().host;
    for (const pin of pins) {
      if (!/^sha256\/[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$/.test(pin)) {
        throw new Error('Expected a sha256/ pin containing a base64-encoded 32-byte SPKI digest');
      }
    }
    for (const pin of pins) { this.rules.push(new PinRule(host, wildcard, pin.substring(7))); }
    return this;
  }

  build(): HiCertificatePinner { return new HiCertificatePinner(this.rules.slice()); }
}

export class HiCertificatePinner {
  private readonly rules: PinRule[];
  constructor(rules: PinRule[] = []) { this.rules = rules.slice(); }
  static builder(): HiCertificatePinnerBuilder { return new HiCertificatePinnerBuilder(); }
  get enabled(): boolean { return this.rules.length !== 0; }

  // The URL supplied by the exchange is already canonicalized. Never match on the caller's Host header.
  forRequest(url: HiUrl): rcp.CertificatePinning[] {
    const result: rcp.CertificatePinning[] = [];
    if (!url.isHttps) { return result; }
    const seen: Set<string> = new Set<string>();
    for (const rule of this.rules) {
      if (rule.matches(url.host) && !seen.has(rule.hash)) {
        seen.add(rule.hash);
        result.push({ kind: 'public-key', hashAlgorithm: 'SHA-256', publicKeyHash: rule.hash });
      }
    }
    return result;
  }
}
