export class HiCookieDomainMatcher {
  static matches(cookieDomain: string, requestHost: string): boolean {
    return HiCookieDomainMatcher.domainMatches(cookieDomain, requestHost);
  }

  static effectiveDomain(cookieDomain: string): string {
    if (cookieDomain.startsWith('.')) {
      return cookieDomain.substring(1).toLowerCase();
    }
    return cookieDomain.toLowerCase();
  }

  static domainMatches(cookieDomain: string, requestHost: string): boolean {
    const domain: string = HiCookieDomainMatcher.effectiveDomain(cookieDomain);
    const host: string = requestHost.toLowerCase();

    if (host === domain) {
      return true;
    }

    if (/^[0-9.]+$/.test(host) || host.includes(':')) { return false; }
    if (host.endsWith('.' + domain)) {
      return true;
    }

    return false;
  }
}
