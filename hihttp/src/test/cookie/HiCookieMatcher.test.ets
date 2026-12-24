import { describe, it, expect } from '@ohos/hypium';
import { HiCookieDomainMatcher } from '../../main/ets/hihttp/cookie/HiCookieDomainMatcher';
import { HiCookiePathMatcher } from '../../main/ets/hihttp/cookie/HiCookiePathMatcher';

export default function hiCookieMatcherTest() {
  describe('HiCookieDomainMatcher', () => {
    it('matches_exact', 0, () => {
      expect(HiCookieDomainMatcher.matches('example.com', 'example.com')).assertTrue();
    });
    it('matches_subdomain', 0, () => {
      expect(HiCookieDomainMatcher.matches('example.com', 'www.example.com')).assertTrue();
    });
    it('noMatch_different', 0, () => {
      expect(HiCookieDomainMatcher.matches('example.com', 'other.com')).assertFalse();
    });
    it('noMatch_suffix', 0, () => {
      expect(HiCookieDomainMatcher.matches('example.com', 'xample.com')).assertFalse();
    });
    it('domainMatches_leadingDot', 0, () => {
      expect(HiCookieDomainMatcher.domainMatches('.example.com', 'www.example.com')).assertTrue();
    });
    it('domainMatches_exact', 0, () => {
      expect(HiCookieDomainMatcher.domainMatches('example.com', 'example.com')).assertTrue();
    });
    it('effectiveDomain_leadingDot', 0, () => {
      expect(HiCookieDomainMatcher.effectiveDomain('.example.com')).assertEqual('example.com');
    });
    it('effectiveDomain_noDot', 0, () => {
      expect(HiCookieDomainMatcher.effectiveDomain('example.com')).assertEqual('example.com');
    });
  });

  describe('HiCookiePathMatcher', () => {
    it('matches_exact', 0, () => {
      expect(HiCookiePathMatcher.matches('/path', '/path')).assertTrue();
    });
    it('matches_subpath', 0, () => {
      expect(HiCookiePathMatcher.matches('/path', '/path/sub')).assertTrue();
    });
    it('matches_trailingSlash', 0, () => {
      expect(HiCookiePathMatcher.matches('/path/', '/path/sub')).assertTrue();
    });
    it('noMatch_different', 0, () => {
      expect(HiCookiePathMatcher.matches('/path', '/other')).assertFalse();
    });
    it('noMatch_prefix', 0, () => {
      expect(HiCookiePathMatcher.matches('/path', '/pathology')).assertFalse();
    });
    it('defaultPath_root', 0, () => {
      expect(HiCookiePathMatcher.defaultPath('/')).assertEqual('/');
    });
    it('defaultPath_subpath', 0, () => {
      expect(HiCookiePathMatcher.defaultPath('/a/b/c')).assertEqual('/a/b');
    });
    it('defaultPath_noTrailingSlash', 0, () => {
      expect(HiCookiePathMatcher.defaultPath('/a')).assertEqual('/');
    });
  });
}
