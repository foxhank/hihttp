import { describe, it, expect } from '@ohos/hypium';
import { HiHandshake } from '../../main/ets/hihttp/ssl/HiHandshake';

export default function hiHandshakeTest() {
  describe('HiHandshake', () => {
    it('constructor_basic', 0, () => {
      const hs: HiHandshake = new HiHandshake('TLSv1.3', 'TLS_AES_128_GCM_SHA256', [], []);
      expect(hs.tlsVersion).assertEqual('TLSv1.3');
      expect(hs.cipherSuite).assertEqual('TLS_AES_128_GCM_SHA256');
      expect(hs.peerCertificates.length).assertEqual(0);
      expect(hs.localCertificates.length).assertEqual(0);
    });

    it('static_get', 0, () => {
      const hs: HiHandshake = HiHandshake.get('TLSv1.2', 'TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256', ['cert1'], []);
      expect(hs.tlsVersion).assertEqual('TLSv1.2');
      expect(hs.peerCertificates.length).assertEqual(1);
    });

    it('toString', 0, () => {
      const hs: HiHandshake = new HiHandshake('TLSv1.3', 'AES', [], []);
      const s: string = hs.toString();
      expect(s.indexOf('TLSv1.3') !== -1).assertTrue();
      expect(s.indexOf('AES') !== -1).assertTrue();
    });

    it('equals', 0, () => {
      const hs1: HiHandshake = new HiHandshake('TLSv1.3', 'AES', [], []);
      const hs2: HiHandshake = new HiHandshake('TLSv1.3', 'AES', ['cert'], []);
      expect(hs1.equals(hs2)).assertFalse();
    });

    it('not_equals', 0, () => {
      const hs1: HiHandshake = new HiHandshake('TLSv1.2', 'AES', [], []);
      const hs2: HiHandshake = new HiHandshake('TLSv1.3', 'AES', [], []);
      expect(hs1.equals(hs2)).assertFalse();
    });
  });
}
