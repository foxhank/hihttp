import { HiUrl } from '../url/HiUrl';
import { HiCookie } from './HiCookie';

export interface HiCookieJar {
  saveFromResponse(url: HiUrl, cookies: HiCookie[]): void;
  loadForRequest(url: HiUrl): HiCookie[];
}

class HiNoCookieJar implements HiCookieJar {
  saveFromResponse(url: HiUrl, cookies: HiCookie[]): void {}
  loadForRequest(url: HiUrl): HiCookie[] { return []; }
}

export class HiCookieJars {
  static readonly NO_COOKIES: HiCookieJar = new HiNoCookieJar();
}
