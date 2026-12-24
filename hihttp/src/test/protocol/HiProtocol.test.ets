import { describe, it, expect } from '@ohos/hypium';
import { HiProtocol, HiProtocolHelper } from '../../main/ets/hihttp/protocol/HiProtocol';

export default function hiProtocolTest() {
  describe('HiProtocol', () => {
    it('HTTP_1_0', 0, () => {
      expect(HiProtocol.HTTP_1_0).assertEqual('http/1.0');
    });
    it('HTTP_1_1', 0, () => {
      expect(HiProtocol.HTTP_1_1).assertEqual('http/1.1');
    });
    it('HTTP_2', 0, () => {
      expect(HiProtocol.HTTP_2).assertEqual('h2');
    });
    it('H2_PRIOR_KNOWLEDGE', 0, () => {
      expect(HiProtocol.H2_PRIOR_KNOWLEDGE).assertEqual('h2_prior_knowledge');
    });
    it('QUIC', 0, () => {
      expect(HiProtocol.QUIC).assertEqual('quic');
    });
    it('HTTP_3', 0, () => {
      expect(HiProtocol.HTTP_3).assertEqual('h3');
    });
  });

  describe('HiProtocolHelper', () => {
    it('get_http11', 0, () => {
      expect(HiProtocolHelper.get('http/1.1')).assertEqual(HiProtocol.HTTP_1_1);
    });
    it('get_http10', 0, () => {
      expect(HiProtocolHelper.get('http/1.0')).assertEqual(HiProtocol.HTTP_1_0);
    });
    it('get_h2', 0, () => {
      expect(HiProtocolHelper.get('h2')).assertEqual(HiProtocol.HTTP_2);
    });
    it('get_h2PriorKnowledge', 0, () => {
      expect(HiProtocolHelper.get('h2_prior_knowledge')).assertEqual(HiProtocol.H2_PRIOR_KNOWLEDGE);
    });
    it('get_quic', 0, () => {
      expect(HiProtocolHelper.get('quic')).assertEqual(HiProtocol.QUIC);
    });
    it('get_h3', 0, () => {
      expect(HiProtocolHelper.get('h3')).assertEqual(HiProtocol.HTTP_3);
    });
    it('get_h3Draft', 0, () => {
      expect(HiProtocolHelper.get('h3-29')).assertEqual(HiProtocol.HTTP_3);
    });
    it('get_unknown_throws', 0, () => {
      let threw: boolean = false;
      try {
        HiProtocolHelper.get('unknown');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
  });
}
