import { rcp } from '@kit.RemoteCommunicationKit';

// This is a single native policy, not an ordered list of TLS fallback attempts.
export class HiTlsPolicy {
  private readonly suites: rcp.CipherSuite[];
  readonly minimum: rcp.TlsVersion;
  readonly maximum: rcp.TlsVersion;
  constructor(minimum: rcp.TlsVersion, maximum: rcp.TlsVersion,
    cipherSuites: rcp.CipherSuite[] = []) {
    this.minimum = minimum;
    this.maximum = maximum;
    const versions: rcp.TlsVersion[] = ['TlsV1.0', 'TlsV1.1', 'TlsV1.2', 'TlsV1.3'];
    if (versions.indexOf(minimum) < 0 || versions.indexOf(maximum) < versions.indexOf(minimum)) {
      throw new Error('Invalid TLS version range');
    }
    this.suites = cipherSuites.slice();
  }

  toRcp(): rcp.TlsVersionRangeOptions {
    const options: rcp.TlsVersionRangeOptions = { min: this.minimum, max: this.maximum };
    if (this.suites.length > 0) { options.cipherSuite = this.suites.slice(); }
    return options;
  }
}
