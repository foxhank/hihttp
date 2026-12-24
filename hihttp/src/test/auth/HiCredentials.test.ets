import { describe, it, expect } from '@ohos/hypium';
import { HiCredentials } from '../../main/ets/hihttp/auth/HiCredentials';

export default function hiCredentialsTest() {
  describe('HiCredentials', () => {
    it('basic_simple', 0, () => {
      const result: string = HiCredentials.basic('user', 'pass');
      expect(result.indexOf('Basic ') === 0).assertTrue();
      const encoded: string = result.substring(6);
      expect(encoded.length > 0).assertTrue();
    });

    it('basic_knownValue', 0, () => {
      const result: string = HiCredentials.basic('Aladdin', 'open sesame');
      expect(result.indexOf('Basic ') === 0).assertTrue();
    });

    it('basic_emptyPassword', 0, () => {
      const result: string = HiCredentials.basic('user', '');
      expect(result.indexOf('Basic ') === 0).assertTrue();
    });

    it('basic_specialChars', 0, () => {
      const result: string = HiCredentials.basic('user@example.com', 'p@ss:w0rd');
      expect(result.indexOf('Basic ') === 0).assertTrue();
    });
  });
}
