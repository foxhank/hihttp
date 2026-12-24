import { HiCookie } from './HiCookie';
import { HiDefaultCookieJar } from './HiDefaultCookieJar';
import { HiCookieSerializer } from './HiCookieSerializer';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';

export class HiPersistentCookieJar extends HiDefaultCookieJar {
  private store: preferences.Preferences | undefined = undefined;
  private readonly prefsName: string = 'hihttp_cookies';

  static async create(context: Context): Promise<HiPersistentCookieJar> {
    const jar: HiPersistentCookieJar = new HiPersistentCookieJar();
    jar.store = await preferences.getPreferences(context, jar.prefsName);
    await jar.loadFromStore();
    return jar;
  }

  protected override onCookiesChanged(): void {
    this.persistToStore();
  }

  private async loadFromStore(): Promise<void> {
    if (this.store === undefined) {
      return;
    }
    const raw: preferences.ValueType = this.store.getSync('cookies', '');
    if (typeof raw === 'string' && raw.length > 0) {
      this.cookies = HiCookieSerializer.deserializeAll(raw);
    }
  }

  // 序列化与内存写入保持同步；落盘改异步 flush：Set-Cookie 高频场景下
  // flushSync 每个响应一次同步 IO 会阻塞，flush 失败仅丢持久化、不影响内存态
  private persistToStore(): void {
    const store: preferences.Preferences | undefined = this.store;
    if (store === undefined) {
      return;
    }
    const data: string = HiCookieSerializer.serializeAll(this.cookies);
    store.putSync('cookies', data);
    store.flush().catch((_e: BusinessError): void => {
    });
  }
}
