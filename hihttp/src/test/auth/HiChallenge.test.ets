import { describe, it, expect } from '@ohos/hypium';
import { HiChallenge } from '../../main/ets/hihttp/auth/HiChallenge';

export default function hiChallengeTest() {
  describe('HiChallenge', () => {
    it('constructor_basic', 0, () => {
      const params: Map<string, string> = new Map<string, string>();
      params.set('realm', 'test');
      const c: HiChallenge = new HiChallenge('Basic', 'test', params);
      expect(c.scheme).assertEqual('Basic');
      expect(c.realm).assertEqual('test');
    });

    it('withCharset', 0, () => {
      const params: Map<string, string> = new Map<string, string>();
      params.set('realm', 'test');
      const c: HiChallenge = new HiChallenge('Basic', 'test', params).withCharset('UTF-8');
      expect(c.authParams.get('charset')).assertEqual('UTF-8');
      expect(c.realm).assertEqual('test');
    });

    it('toString_basic', 0, () => {
      const params: Map<string, string> = new Map<string, string>();
      const c: HiChallenge = new HiChallenge('Basic', 'Access', params);
      const s: string = c.toString();
      expect(s.indexOf('Basic') !== -1).assertTrue();
      expect(s.indexOf('Access') !== -1).assertTrue();
    });

    it('equals_same', 0, () => {
      const p1: Map<string, string> = new Map<string, string>();
      p1.set('realm', 'test');
      const p2: Map<string, string> = new Map<string, string>();
      p2.set('realm', 'test');
      const a: HiChallenge = new HiChallenge('Basic', 'test', p1);
      const b: HiChallenge = new HiChallenge('Basic', 'test', p2);
      expect(a.equals(b)).assertTrue();
    });

    it('equals_diffScheme', 0, () => {
      const p1: Map<string, string> = new Map<string, string>();
      const p2: Map<string, string> = new Map<string, string>();
      const a: HiChallenge = new HiChallenge('Basic', 'r', p1);
      const b: HiChallenge = new HiChallenge('Digest', 'r', p2);
      expect(a.equals(b)).assertFalse();
    });

    it('equals_diffRealm', 0, () => {
      const p1: Map<string, string> = new Map<string, string>();
      const p2: Map<string, string> = new Map<string, string>();
      const a: HiChallenge = new HiChallenge('Basic', 'r1', p1);
      const b: HiChallenge = new HiChallenge('Basic', 'r2', p2);
      expect(a.equals(b)).assertFalse();
    });

    it('withCharset_preservesExisting', 0, () => {
      const params: Map<string, string> = new Map<string, string>();
      params.set('realm', 'test');
      params.set('qop', 'auth');
      const c: HiChallenge = new HiChallenge('Digest', 'test', params).withCharset('UTF-8');
      expect(c.authParams.get('qop')).assertEqual('auth');
      expect(c.authParams.get('charset')).assertEqual('UTF-8');
    });
  });
}
