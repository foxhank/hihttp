export class HiHandshake {
  readonly tlsVersion: string;
  readonly cipherSuite: string;
  private readonly peer: string[];
  get peerCertificates(): string[] { return this.peer.slice(); }
  private readonly local: string[];
  get localCertificates(): string[] { return this.local.slice(); }

  constructor(
    tlsVersion: string, cipherSuite: string,
    peerCertificates: string[], localCertificates: string[]
  ) {
    this.tlsVersion = tlsVersion;
    this.cipherSuite = cipherSuite;
    this.peer = peerCertificates.slice();
    this.local = localCertificates.slice();
  }

  static get(tlsVersion: string, cipherSuite: string,
    peerCertificates: string[], localCertificates: string[]): HiHandshake {
    return new HiHandshake(tlsVersion, cipherSuite, peerCertificates, localCertificates);
  }

  toString(): string {
    return 'Handshake{tlsVersion=' + this.tlsVersion +
      ', cipherSuite=' + this.cipherSuite +
      ', peerCertificates=' + this.peerCertificates.length +
      ', localCertificates=' + this.localCertificates.length + '}';
  }

  equals(other: HiHandshake): boolean {
    return this.tlsVersion === other.tlsVersion &&
      this.cipherSuite === other.cipherSuite && this.peer.length === other.peer.length &&
      this.local.length === other.local.length && this.peer.every((v: string, i: number): boolean => v === other.peer[i]) &&
      this.local.every((v: string, i: number): boolean => v === other.local[i]);
  }
}
