// 纯 ArkTS SHA-256（FIPS 180-4）。
// cryptoFramework 的 Md 接口全异步，不适用于缓存键这类同步热路径；
// 本实现仅用于缓存键生成，不承载安全属性。
export class HiSha256 {
  private static readonly K: number[] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ];

  static sha256Hex(input: Uint8Array): string {
    const h: number[] = [
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
      0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
    ];
    const bitLen: number = input.length * 8;
    const paddedLen: number = (((input.length + 8) >> 6) << 6) + 64;
    const msg: Uint8Array = new Uint8Array(paddedLen);
    msg.set(input);
    msg[input.length] = 0x80;
    const lenHigh: number = Math.floor(bitLen / 0x100000000);
    const lenLow: number = bitLen >>> 0;
    msg[paddedLen - 8] = (lenHigh >>> 24) & 0xFF;
    msg[paddedLen - 7] = (lenHigh >>> 16) & 0xFF;
    msg[paddedLen - 6] = (lenHigh >>> 8) & 0xFF;
    msg[paddedLen - 5] = lenHigh & 0xFF;
    msg[paddedLen - 4] = (lenLow >>> 24) & 0xFF;
    msg[paddedLen - 3] = (lenLow >>> 16) & 0xFF;
    msg[paddedLen - 2] = (lenLow >>> 8) & 0xFF;
    msg[paddedLen - 1] = lenLow & 0xFF;

    const w: number[] = new Array<number>(64);
    for (let off: number = 0; off < paddedLen; off += 64) {
      for (let t: number = 0; t < 16; t++) {
        const j: number = off + t * 4;
        w[t] = ((msg[j] << 24) | (msg[j + 1] << 16) | (msg[j + 2] << 8) | msg[j + 3]) | 0;
      }
      for (let t: number = 16; t < 64; t++) {
        const x: number = w[t - 15];
        const y: number = w[t - 2];
        const s0: number = (HiSha256.rotr(x, 7) ^ HiSha256.rotr(x, 18) ^ (x >>> 3)) | 0;
        const s1: number = (HiSha256.rotr(y, 17) ^ HiSha256.rotr(y, 19) ^ (y >>> 10)) | 0;
        w[t] = (w[t - 16] + s0 + w[t - 7] + s1) | 0;
      }
      let a: number = h[0];
      let b: number = h[1];
      let c: number = h[2];
      let d: number = h[3];
      let e: number = h[4];
      let f: number = h[5];
      let g: number = h[6];
      let hh: number = h[7];
      for (let t: number = 0; t < 64; t++) {
        const S1: number = (HiSha256.rotr(e, 6) ^ HiSha256.rotr(e, 11) ^ HiSha256.rotr(e, 25)) | 0;
        const ch: number = ((e & f) ^ (~e & g)) | 0;
        const temp1: number = (hh + S1 + ch + HiSha256.K[t] + w[t]) | 0;
        const S0: number = (HiSha256.rotr(a, 2) ^ HiSha256.rotr(a, 13) ^ HiSha256.rotr(a, 22)) | 0;
        const maj: number = ((a & b) ^ (a & c) ^ (b & c)) | 0;
        const temp2: number = (S0 + maj) | 0;
        hh = g;
        g = f;
        f = e;
        e = (d + temp1) | 0;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) | 0;
      }
      h[0] = (h[0] + a) | 0;
      h[1] = (h[1] + b) | 0;
      h[2] = (h[2] + c) | 0;
      h[3] = (h[3] + d) | 0;
      h[4] = (h[4] + e) | 0;
      h[5] = (h[5] + f) | 0;
      h[6] = (h[6] + g) | 0;
      h[7] = (h[7] + hh) | 0;
    }

    const digits: string = '0123456789abcdef';
    let result: string = '';
    for (let i: number = 0; i < 8; i++) {
      const word: number = h[i] >>> 0;
      result += digits[(word >>> 28) & 0x0F];
      result += digits[(word >>> 24) & 0x0F];
      result += digits[(word >>> 20) & 0x0F];
      result += digits[(word >>> 16) & 0x0F];
      result += digits[(word >>> 12) & 0x0F];
      result += digits[(word >>> 8) & 0x0F];
      result += digits[(word >>> 4) & 0x0F];
      result += digits[word & 0x0F];
    }
    return result;
  }

  private static rotr(x: number, n: number): number {
    return ((x >>> n) | (x << (32 - n))) | 0;
  }
}
