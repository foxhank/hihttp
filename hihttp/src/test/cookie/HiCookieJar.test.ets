import { describe, it, expect } from '@ohos/hypium';
import { HiDefaultCookieJar } from '../../main/ets/hihttp/cookie/HiDefaultCookieJar';
import { HiCookieJar, HiCookieJars } from '../../main/ets/hihttp/cookie/HiCookieJar';
import { HiCookie } from '../../main/ets/hihttp/cookie/HiCookie';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

export default function hiCookieJarTest() {
  describe('HiDefaultCookieJar', () => {
    it('saveAndLoad_basic', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://example.com/path');
      const cookie: HiCookie = HiCookie.builder()
        .name('sid')
        .value('abc')
        .domain('example.com')
        .path('/')
        .hostOnly(true)
        .build();
      jar.saveFromResponse(url, [cookie]);
      const loaded: HiCookie[] = jar.loadForRequest(url);
      expect(loaded.length).assertEqual(1);
      expect(loaded[0].name).assertEqual('sid');
    });

    it('saveOverwrites', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const c1: HiCookie = HiCookie.builder().name('id').value('old').domain('example.com').path('/').hostOnly(true).build();
      const c2: HiCookie = HiCookie.builder().name('id').value('new').domain('example.com').path('/').hostOnly(true).build();
      jar.saveFromResponse(url, [c1]);
      jar.saveFromResponse(url, [c2]);
      const loaded: HiCookie[] = jar.loadForRequest(url);
      expect(loaded.length).assertEqual(1);
      expect(loaded[0].value).assertEqual('new');
    });

    it('loadFilters_domainMismatch', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://other.com/');
      const cookie: HiCookie = HiCookie.builder()
        .name('sid')
        .value('abc')
        .domain('example.com')
        .path('/')
        .build();
      jar.saveFromResponse(url, [cookie]);
      const loaded: HiCookie[] = jar.loadForRequest(url);
      expect(loaded.length).assertEqual(0);
    });

    it('loadFilters_secureOnHttp', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const httpsUrl: HiUrl = HiUrl.parse('https://example.com/');
      const httpUrl: HiUrl = HiUrl.parse('http://example.com/');
      const cookie: HiCookie = HiCookie.builder()
        .name('sid')
        .value('abc')
        .domain('example.com')
        .path('/')
        .secure(true)
        .hostOnly(true)
        .build();
      jar.saveFromResponse(httpsUrl, [cookie]);
      const loaded: HiCookie[] = jar.loadForRequest(httpUrl);
      expect(loaded.length).assertEqual(0);
    });

    it('reset', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie = HiCookie.builder().name('x').value('1').domain('example.com').path('/').hostOnly(true).build();
      jar.saveFromResponse(url, [cookie]);
      jar.reset();
      const loaded: HiCookie[] = jar.loadForRequest(url);
      expect(loaded.length).assertEqual(0);
    });

    it('getAllCookies', 0, () => {
      const jar: HiDefaultCookieJar = new HiDefaultCookieJar();
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const c1: HiCookie = HiCookie.builder().name('a').value('1').domain('example.com').path('/').hostOnly(true).build();
      const c2: HiCookie = HiCookie.builder().name('b').value('2').domain('example.com').path('/').hostOnly(true).build();
      jar.saveFromResponse(url, [c1, c2]);
      const all: HiCookie[] = jar.getAllCookies();
      expect(all.length).assertEqual(2);
    });
  });

  describe('HiCookieJars', () => {
    it('NO_COOKIES_returnsEmpty', 0, () => {
      const jar: HiCookieJar = HiCookieJars.NO_COOKIES;
      const url: HiUrl = HiUrl.parse('https://example.com/');
      expect(jar.loadForRequest(url).length).assertEqual(0);
    });

    it('NO_COOKIES_saveIsNoop', 0, () => {
      const jar: HiCookieJar = HiCookieJars.NO_COOKIES;
      const url: HiUrl = HiUrl.parse('https://example.com/');
      const cookie: HiCookie = HiCookie.builder().name('a').value('b').domain('example.com').path('/').hostOnly(true).build();
      jar.saveFromResponse(url, [cookie]);
      expect(jar.loadForRequest(url).length).assertEqual(0);
    });
  });
}
