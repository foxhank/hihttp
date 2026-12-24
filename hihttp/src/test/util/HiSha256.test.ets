import { describe, it, expect } from '@ohos/hypium';
import { HiSha256 } from '../../main/ets/hihttp/util/HiSha256';
import { HiUrlCodec } from '../../main/ets/hihttp/url/HiUrlCodec';

function utf8(s: string): Uint8Array {
  return HiUrlCodec.utf8BytesOf(s);
}

// FIPS 180-4 标准测试向量
export default function hiSha256Test() {
  describe('HiSha256', () => {
    it('empty_vector', 0, () => {
      expect(HiSha256.sha256Hex(utf8('')))
        .assertEqual('e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    });

    it('abc_vector', 0, () => {
      expect(HiSha256.sha256Hex(utf8('abc')))
        .assertEqual('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    });

    it('two_block_padding_boundary', 0, () => {
      // 56 字节输入恰好落在 padding 边界，验证多块处理
      expect(HiSha256.sha256Hex(utf8('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')))
        .assertEqual('248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1');
    });

    it('million_a_vector', 0, () => {
      // 100 万个 'a'（0x61），验证长度高位字与多块累积
      const data: Uint8Array = new Uint8Array(1000000);
      data.fill(0x61);
      expect(HiSha256.sha256Hex(data))
        .assertEqual('cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0');
    });

    it('deterministic', 0, () => {
      expect(HiSha256.sha256Hex(utf8('hello'))).assertEqual(HiSha256.sha256Hex(utf8('hello')));
      expect(HiSha256.sha256Hex(utf8('hello')) !== HiSha256.sha256Hex(utf8('hellp'))).assertTrue();
    });
  });
}
