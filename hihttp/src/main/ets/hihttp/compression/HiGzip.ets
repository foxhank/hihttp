// 纯 ArkTS gzip 解码器（RFC 1952 封装 + RFC 1951 DEFLATE + CRC32 校验）。
// rcp 传输层是否透明解压无文档承诺：若已解压，body 不含 gzip magic，调用方跳过；
// 若未解压，本实现保证 body.string() 拿到的始终是明文。编码使用固定 Huffman 表及 32 KiB 回溯窗口。

// CRC32（ISO 3309，zlib 多项式 0xEDB88320）
class HiCrc32 {
  private static readonly TABLE: number[] = HiCrc32.buildTable();
  private value_: number = 0xFFFFFFFF;

  private static buildTable(): number[] {
    const table: number[] = new Array<number>(256);
    for (let n: number = 0; n < 256; n++) {
      let c: number = n;
      for (let k: number = 0; k < 8; k++) {
        c = (c & 1) !== 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[n] = c;
    }
    return table;
  }

  update(data: Uint8Array, start: number, end: number): void {
    let c: number = this.value_;
    for (let i: number = start; i < end; i++) {
      c = HiCrc32.TABLE[(c ^ data[i]) & 0xFF] ^ (c >>> 8);
    }
    this.value_ = c;
  }

  getValue(): number {
    return (this.value_ ^ 0xFFFFFFFF) >>> 0;
  }
}

// 可增长输出缓冲：gzip 场景初始容量取自 ISIZE，DEFLATE 场景按需倍增
class HiOutputBuffer {
  private buf: Uint8Array;
  private len_: number = 0;

  constructor(initialCapacity: number) {
    this.buf = new Uint8Array(initialCapacity > 0 ? initialCapacity : 256);
  }

  get length(): number {
    return this.len_;
  }

  byteAt(index: number): number {
    return this.buf[index];
  }

  private ensure(extra: number): void {
    if (this.len_ + extra <= this.buf.length) {
      return;
    }
    let capacity: number = this.buf.length * 2;
    while (capacity < this.len_ + extra) {
      capacity *= 2;
    }
    const grown: Uint8Array = new Uint8Array(capacity);
    grown.set(this.buf.subarray(0, this.len_));
    this.buf = grown;
  }

  appendByte(b: number): void {
    this.ensure(1);
    this.buf[this.len_] = b & 0xFF;
    this.len_++;
  }

  appendBytes(data: Uint8Array, start: number, count: number): void {
    this.ensure(count);
    this.buf.set(data.subarray(start, start + count), this.len_);
    this.len_ += count;
  }

  toUint8Array(): Uint8Array {
    return this.buf.subarray(0, this.len_);
  }
}

// 码长 -> 规范霍夫曼表（puff 算法：按码长计数 + 符号有序数组）
class HiHuffmanTable {
  private readonly count: number[] = new Array<number>(16);
  private readonly symbol: number[];

  constructor(lengths: number[], offset: number, length: number) {
    for (let i: number = 0; i < this.count.length; i++) {
      this.count[i] = 0;
    }
    for (let i: number = 0; i < length; i++) {
      this.count[lengths[offset + i]]++;
    }
    if (this.count[0] === length) {
      // 全零码长：无任何编码（合法，见 RFC 1951 距离表为空的情况）
      this.symbol = [];
      return;
    }
    // 超长检查（left 为剩余可用编码空间）
    let left: number = 1;
    for (let len: number = 1; len <= 15; len++) {
      left = (left << 1) - this.count[len];
      if (left < 0) {
        throw new Error('invalid huffman code lengths');
      }
    }
    // 按码长从小到大排列符号的偏移表
    const offsets: number[] = new Array<number>(16);
    offsets[1] = 0;
    for (let len: number = 1; len < 15; len++) {
      offsets[len + 1] = offsets[len] + this.count[len];
    }
    this.symbol = new Array<number>(length);
    for (let i: number = 0; i < length; i++) {
      const len: number = lengths[offset + i];
      if (len !== 0) {
        this.symbol[offsets[len]] = i;
        offsets[len]++;
      }
    }
  }

  decode(reader: HiBitReader): number {
    let code: number = 0;
    let first: number = 0;
    let index: number = 0;
    for (let len: number = 1; len <= 15; len++) {
      code |= reader.bits(1);
      const cnt: number = this.count[len];
      if (code - first < cnt) {
        return this.symbol[index + (code - first)];
      }
      index += cnt;
      first = (first + cnt) << 1;
      code <<= 1;
    }
    throw new Error('invalid huffman code');
  }
}

class HiBitReader {
  private readonly data: Uint8Array;
  private pos: number = 0;
  private bitBuf: number = 0;
  private bitCnt: number = 0;

  constructor(data: Uint8Array, start: number) {
    this.data = data;
    this.pos = start;
  }

  // 读 need 位（LSB 在前），越界抛错
  bits(need: number): number {
    let value: number = this.bitBuf;
    while (this.bitCnt < need) {
      if (this.pos >= this.data.length) {
        throw new Error('unexpected end of deflate stream');
      }
      value |= (this.data[this.pos++] << this.bitCnt);
      this.bitCnt += 8;
    }
    this.bitBuf = value >>> need;
    this.bitCnt -= need;
    return value & ((1 << need) - 1);
  }

  // 对齐到字节边界（存储块用）
  alignToByte(): void {
    this.bitBuf = 0;
    this.bitCnt = 0;
  }

  // 当前字节位置（alignToByte 后即为 deflate 流结束偏移）
  position(): number {
    return this.pos;
  }

  remaining(): number {
    return this.data.length - this.pos;
  }
}

class HiInflateResult {
  readonly output: Uint8Array;
  readonly endPos: number;

  constructor(output: Uint8Array, endPos: number) {
    this.output = output;
    this.endPos = endPos;
  }
}

class HiInflate {
  private static readonly MAX_BITS: number = 15;
  // 长度码 257..285 的基础值与额外位数（RFC 1951 3.2.5）
  static readonly LENGTH_BASE: number[] = [
    3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
    35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258
  ];
  static readonly LENGTH_EXTRA: number[] = [
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
    3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0
  ];
  // 距离码 0..29 的基础值与额外位数
  static readonly DIST_BASE: number[] = [
    1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
    257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145,
    8193, 12289, 16385, 24577
  ];
  static readonly DIST_EXTRA: number[] = [
    0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
    7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13
  ];

  // 解压原始 DEFLATE 流（不含 gzip 头尾）；返回输出与消费到的字节位置
  //（最终块后对齐到字节，供 gzip 尾部定位）；initialCapacity 仅作输出预分配提示
  static inflate(data: Uint8Array, start: number, end: number, initialCapacity: number): HiInflateResult {
    const reader: HiBitReader = new HiBitReader(data.subarray(0, end), start);
    const out: HiOutputBuffer = new HiOutputBuffer(initialCapacity);

    let last: number = 0;
    do {
      last = reader.bits(1);
      const type: number = reader.bits(2);
      if (type === 0) {
        HiInflate.inflateStored(reader, out);
      } else if (type === 1) {
        HiInflate.inflateFixed(reader, out);
      } else if (type === 2) {
        HiInflate.inflateDynamic(reader, out);
      } else {
        throw new Error('invalid deflate block type');
      }
    } while (last === 0);

    // 丢弃当前字节的剩余位，得到成员 deflate 流的结束偏移
    reader.alignToByte();
    return new HiInflateResult(out.toUint8Array(), reader.position());
  }

  // 存储块：对齐后 LEN/NLEN + 原样字节
  private static inflateStored(reader: HiBitReader, out: HiOutputBuffer): void {
    reader.alignToByte();
    // alignToByte 丢弃缓冲位后，bits(16) 仍从当前字节起读
    const len: number = reader.bits(16);
    const nlen: number = reader.bits(16);
    if ((len ^ nlen) !== 0xFFFF) {
      throw new Error('invalid stored block lengths');
    }
    for (let i: number = 0; i < len; i++) {
      out.appendByte(reader.bits(8));
    }
  }

  private static fixedLiteralTable: HiHuffmanTable | undefined = undefined;
  private static fixedDistanceTable: HiHuffmanTable | undefined = undefined;

  private static getFixedTables(): void {
    if (HiInflate.fixedLiteralTable !== undefined && HiInflate.fixedDistanceTable !== undefined) {
      return;
    }
    const lengths: number[] = new Array<number>(288);
    for (let i: number = 0; i < 144; i++) { lengths[i] = 8; }
    for (let i: number = 144; i < 256; i++) { lengths[i] = 9; }
    for (let i: number = 256; i < 280; i++) { lengths[i] = 7; }
    for (let i: number = 280; i < 288; i++) { lengths[i] = 8; }
    HiInflate.fixedLiteralTable = new HiHuffmanTable(lengths, 0, lengths.length);
    const distLengths: number[] = new Array<number>(30);
    for (let i: number = 0; i < 30; i++) { distLengths[i] = 5; }
    HiInflate.fixedDistanceTable = new HiHuffmanTable(distLengths, 0, distLengths.length);
  }

  private static inflateFixed(reader: HiBitReader, out: HiOutputBuffer): void {
    HiInflate.getFixedTables();
    HiInflate.inflateCodes(reader, out,
      HiInflate.fixedLiteralTable as HiHuffmanTable, HiInflate.fixedDistanceTable as HiHuffmanTable);
  }

  private static inflateDynamic(reader: HiBitReader, out: HiOutputBuffer): void {
    const nlen: number = reader.bits(5) + 257;
    const ndist: number = reader.bits(5) + 1;
    const ncode: number = reader.bits(4) + 4;
    if (nlen > 286 || ndist > 30) {
      throw new Error('too many length or distance symbols');
    }

    // 码长码的码长（固定顺序，见 RFC 1951 3.2.7）
    const order: number[] = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];
    const codeLengths: number[] = new Array<number>(19);
    for (let i: number = 0; i < 19; i++) { codeLengths[i] = 0; }
    for (let i: number = 0; i < ncode; i++) {
      codeLengths[order[i]] = reader.bits(3);
    }
    const codeTable: HiHuffmanTable = new HiHuffmanTable(codeLengths, 0, 19);

    // 解码字面量/长度与距离两张表的码长（16/17/18 为重复指令）
    const lengths: number[] = new Array<number>(nlen + ndist);
    let index: number = 0;
    while (index < nlen + ndist) {
      const symbol: number = codeTable.decode(reader);
      if (symbol < 16) {
        lengths[index] = symbol;
        index++;
      } else {
        let repeatLen: number = 0;
        let repeatCount: number = 0;
        if (symbol === 16) {
          if (index === 0) {
            throw new Error('invalid repeat with no previous length');
          }
          repeatLen = lengths[index - 1];
          repeatCount = reader.bits(2) + 3;
        } else if (symbol === 17) {
          repeatLen = 0;
          repeatCount = reader.bits(3) + 3;
        } else {
          repeatLen = 0;
          repeatCount = reader.bits(7) + 11;
        }
        if (index + repeatCount > nlen + ndist) {
          throw new Error('too many lengths');
        }
        for (let i: number = 0; i < repeatCount; i++) {
          lengths[index] = repeatLen;
          index++;
        }
      }
    }
    if (lengths[256] === 0) {
      throw new Error('missing end-of-block code');
    }

    const literalTable: HiHuffmanTable = new HiHuffmanTable(lengths, 0, nlen);
    const distanceTable: HiHuffmanTable = new HiHuffmanTable(lengths, nlen, ndist);
    HiInflate.inflateCodes(reader, out, literalTable, distanceTable);
  }

  private static inflateCodes(reader: HiBitReader, out: HiOutputBuffer,
    literalTable: HiHuffmanTable, distanceTable: HiHuffmanTable): void {
    while (true) {
      const symbol: number = literalTable.decode(reader);
      if (symbol < 256) {
        out.appendByte(symbol);
      } else if (symbol === 256) {
        return;
      } else {
        const lenIdx: number = symbol - 257;
        if (lenIdx >= HiInflate.LENGTH_BASE.length) {
          throw new Error('invalid length symbol');
        }
        const length: number = HiInflate.LENGTH_BASE[lenIdx] + reader.bits(HiInflate.LENGTH_EXTRA[lenIdx]);
        const distSymbol: number = distanceTable.decode(reader);
        if (distSymbol >= HiInflate.DIST_BASE.length) {
          throw new Error('invalid distance symbol');
        }
        const dist: number = HiInflate.DIST_BASE[distSymbol] + reader.bits(HiInflate.DIST_EXTRA[distSymbol]);
        if (dist > out.length) {
          throw new Error('distance too far back');
        }
        // 距离可能小于写入长度（重叠复制），必须逐字节回拷
        const windowStart: number = out.length - dist;
        for (let i: number = 0; i < length; i++) {
          out.appendByte(out.byteAt(windowStart + i));
        }
      }
    }
  }
}

class HiGzipMember {
  readonly output: Uint8Array;
  readonly end: number;

  constructor(output: Uint8Array, end: number) {
    this.output = output;
    this.end = end;
  }
}

class HiDeflateWriter {
  readonly out: HiOutputBuffer = new HiOutputBuffer(256);
  private pending: number = 0;
  private count: number = 0;

  bits(value: number, width: number): void {
    this.pending |= value << this.count;
    this.count += width;
    while (this.count >= 8) {
      this.out.appendByte(this.pending);
      this.pending >>>= 8;
      this.count -= 8;
    }
  }

  code(value: number, width: number): void {
    let reversed: number = 0;
    for (let i: number = 0; i < width; i++) {
      reversed = (reversed << 1) | ((value >>> i) & 1);
    }
    this.bits(reversed, width);
  }

  literal(symbol: number): void {
    if (symbol < 144) { this.code(symbol + 48, 8); }
    else if (symbol < 256) { this.code(symbol + 256, 9); }
    else if (symbol < 280) { this.code(symbol - 256, 7); }
    else { this.code(symbol - 88, 8); }
  }

  finish(): void {
    if (this.count > 0) { this.out.appendByte(this.pending); }
  }

  word(value: number): void {
    for (let i: number = 0; i < 4; i++) { this.out.appendByte(value >>> (8 * i)); }
  }
}

export class HiGzip {
  static encode(data: Uint8Array): Uint8Array {
    const writer: HiDeflateWriter = new HiDeflateWriter();
    const header: Uint8Array = new Uint8Array([31, 139, 8, 0, 0, 0, 0, 0, 0, 0]);
    writer.out.appendBytes(header, 0, header.length);
    writer.bits(3, 3);
    const latest: Int32Array = new Int32Array(32768);
    latest.fill(-1);
    let pos: number = 0;
    while (pos < data.length) {
      let length: number = 0;
      let distance: number = 0;
      if (pos + 2 < data.length) {
        const slot: number = ((data[pos] * 251 + data[pos + 1]) * 251 + data[pos + 2]) & 32767;
        const prior: number = latest[slot];
        latest[slot] = pos;
        distance = pos - prior;
        if (prior >= 0 && distance <= 32768) {
          const limit: number = Math.min(258, data.length - pos);
          while (length < limit && data[prior + length] === data[pos + length]) { length++; }
        }
      }
      if (length < 3) { writer.literal(data[pos++]); continue; }
      let li: number = 0;
      while (li + 1 < HiInflate.LENGTH_BASE.length && HiInflate.LENGTH_BASE[li + 1] <= length) { li++; }
      writer.literal(257 + li);
      writer.bits(length - HiInflate.LENGTH_BASE[li], HiInflate.LENGTH_EXTRA[li]);
      let di: number = 0;
      while (di + 1 < HiInflate.DIST_BASE.length && HiInflate.DIST_BASE[di + 1] <= distance) { di++; }
      writer.code(di, 5);
      writer.bits(distance - HiInflate.DIST_BASE[di], HiInflate.DIST_EXTRA[di]);
      pos += length;
    }
    writer.literal(256);
    writer.finish();
    const crc: HiCrc32 = new HiCrc32();
    crc.update(data, 0, data.length);
    writer.word(crc.getValue());
    writer.word(data.length);
    return writer.out.toUint8Array();
  }

  // 解码 gzip 流（RFC 1952），支持多成员拼接（逐成员 CRC32/ISIZE 校验）。
  // 结构非法或任一成员校验失败时抛 Error
  static decode(data: Uint8Array): Uint8Array {
    const chunks: Uint8Array[] = [];
    let total: number = 0;
    let pos: number = 0;
    let memberCount: number = 0;
    while (pos + 2 <= data.length && data[pos] === 0x1F && data[pos + 1] === 0x8B) {
      const member: HiGzipMember = HiGzip.decodeMember(data, pos);
      pos = member.end;
      chunks.push(member.output);
      total += member.output.length;
      memberCount++;
    }
    if (memberCount === 0) {
      throw new Error('not a gzip stream');
    }
    if (pos !== data.length) {
      // 尾部残留非 gzip 内容（成员间垃圾字节）：与 zlib 行为一致，视为截断错误
      throw new Error('trailing garbage after gzip member');
    }
    if (chunks.length === 1) {
      return chunks[0];
    }
    const merged: Uint8Array = new Uint8Array(total);
    let offset: number = 0;
    for (let i: number = 0; i < chunks.length; i++) {
      merged.set(chunks[i], offset);
      offset += chunks[i].length;
    }
    return merged;
  }

  // 从 from 起解码单个 gzip 成员，返回输出字节与成员结束位置（含 8 字节尾部）
  private static decodeMember(data: Uint8Array, from: number): HiGzipMember {
    if (data.length - from < 18) {
      throw new Error('gzip data too short');
    }
    if (data[from + 2] !== 8) {
      throw new Error('unsupported compression method: ' + data[from + 2]);
    }
    const flg: number = data[from + 3];
    // 保留位不校验：Java/Python 解码器同样容忍，避免拒绝现实中的罕见流

    let pos: number = from + 10;
    if ((flg & 0x04) !== 0) {
      // FEXTRA
      if (pos + 2 > data.length) {
        throw new Error('truncated gzip header');
      }
      const xlen: number = data[pos] | (data[pos + 1] << 8);
      pos += 2 + xlen;
    }
    if ((flg & 0x08) !== 0) {
      // FNAME：以 0 结尾
      while (pos < data.length && data[pos] !== 0) { pos++; }
      pos++;
    }
    if ((flg & 0x10) !== 0) {
      // FCOMMENT：以 0 结尾
      while (pos < data.length && data[pos] !== 0) { pos++; }
      pos++;
    }
    if ((flg & 0x02) !== 0) {
      // FHCRC
      pos += 2;
    }
    if (pos > data.length - 8) {
      throw new Error('truncated gzip header');
    }

    const result: HiInflateResult = HiInflate.inflate(data, pos, data.length, 256);
    const out: Uint8Array = result.output;
    const trailerEnd: number = result.endPos + 8;
    if (trailerEnd > data.length) {
      throw new Error('truncated gzip trailer');
    }

    const expectedCrc: number = (data[result.endPos] | (data[result.endPos + 1] << 8)
      | (data[result.endPos + 2] << 16) | (data[result.endPos + 3] << 24)) >>> 0;
    const expectedSize: number = (data[result.endPos + 4] | (data[result.endPos + 5] << 8)
      | (data[result.endPos + 6] << 16) | (data[result.endPos + 7] << 24)) >>> 0;
    const crc: HiCrc32 = new HiCrc32();
    crc.update(out, 0, out.length);
    if (crc.getValue() !== expectedCrc) {
      throw new Error('gzip crc32 mismatch');
    }
    if ((out.length % 4294967296) !== expectedSize) {
      throw new Error('gzip isize mismatch');
    }
    return new HiGzipMember(out, trailerEnd);
  }

  static isGzip(data: Uint8Array): boolean {
    return data.length >= 2 && data[0] === 0x1F && data[1] === 0x8B;
  }
}
