export class HiChallenge {
  readonly scheme: string;
  readonly realm: string;
  readonly token68: string | undefined;
  private readonly params: Map<string, string> = new Map<string, string>();

  get authParams(): Map<string, string> {
    return new Map<string, string>(this.params);
  }

  constructor(scheme: string, realm: string, authParams: Map<string, string>, token68?: string) {
    this.scheme = scheme;
    authParams.forEach((value: string, key: string): void => { this.params.set(key.toLowerCase(), value); });
    if (realm !== '' && !this.params.has('realm')) { this.params.set('realm', realm); }
    this.realm = this.params.get('realm') ?? realm;
    this.token68 = token68;
  }

  withCharset(charset: string): HiChallenge {
    const newParams: Map<string, string> = new Map<string, string>();
    this.params.forEach((value: string, key: string): void => {
      newParams.set(key, value);
    });
    newParams.set('charset', charset);
    return new HiChallenge(this.scheme, this.realm, newParams, this.token68);
  }

  toString(): string {
    let result: string = this.scheme + ' realm="' + this.realm + '"';
    this.params.forEach((value: string, key: string): void => {
      if (key !== 'realm') {
        result += ', ' + key + '="' + value + '"';
      }
    });
    return result;
  }

  equals(other: HiChallenge): boolean {
    if (this.scheme !== other.scheme || this.token68 !== other.token68) { return false; }
    if (this.realm !== other.realm) { return false; }
    if (this.params.size !== other.params.size) { return false; }
    let match: boolean = true;
    this.params.forEach((value: string, key: string): void => {
      const otherVal: string | undefined = other.params.get(key);
      if (otherVal !== value) { match = false; }
    });
    return match;
  }
}
