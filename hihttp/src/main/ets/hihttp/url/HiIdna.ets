import { IDNA_ROWS } from './HiIdnaData';

const digits: string = 'abcdefghijklmnopqrstuvwxyz0123456789';
const ends: number[] = [];
const ops: string[] = [];

function mapped(cp: number): string {
  if (ends.length === 0) {
    for (const block of IDNA_ROWS) {
      for (const entry of block.split(';')) {
        const cut: number = entry.indexOf(',');
        ends.push(parseInt(entry.substring(0, cut), 16));
        ops.push(entry.substring(cut + 1));
      }
    }
  }
  let lo: number = 0;
  let hi: number = ends.length - 1;
  while (lo < hi) {
    const mid: number = (lo + hi) >>> 1;
    if (ends[mid] < cp) { lo = mid + 1; } else { hi = mid; }
  }
  const op: string = ops[lo];
  if (op === '!') { throw new Error('Disallowed IDNA code point'); }
  if (op === '_') { return ''; }
  if (op === '=') { return String.fromCodePoint(cp); }
  if (op.startsWith('d')) { return String.fromCodePoint(cp + Number(op.substring(1))); }
  return op.substring(1).split('.').map((v: string): string => String.fromCodePoint(parseInt(v, 16))).join('');
}

// RFC 3492 section 6.1.
function adapt(delta: number, count: number, first: boolean): number {
  delta = Math.floor(delta / (first ? 700 : 2));
  delta += Math.floor(delta / count);
  let k: number = 0;
  while (delta > 455) { delta = Math.floor(delta / 35); k += 36; }
  return k + Math.floor(36 * delta / (delta + 38));
}

function decodeLabel(label: string): string {
  if (!label.startsWith('xn--')) { return label; }
  const payload: string = label.substring(4);
  if (payload.length > 64) { throw new Error('Invalid A-label length'); }
  const cut: number = payload.lastIndexOf('-');
  const basic: string = cut < 0 ? '' : payload.substring(0, cut);
  if (!/^[a-z0-9-]*$/.test(basic)) { throw new Error('Invalid A-label prefix'); }
  const out: number[] = basic.split('').map((c: string): number => c.charCodeAt(0));
  let p: number = cut + 1;
  let bias: number = 72;
  let n: number = 128;
  let i: number = 0;
  while (p < payload.length) {
    const old: number = i;
    let w: number = 1;
    for (let k: number = 36; ; k += 36) {
      if (p >= payload.length) { throw new Error('Truncated A-label'); }
      const digit: number = digits.indexOf(payload[p++]);
      if (digit < 0 || i + w * digit > 2147483647) { throw new Error('Invalid A-label'); }
      i += w * digit;
      const t: number = Math.max(1, Math.min(k - bias, 26));
      if (digit < t) { break; }
      w *= 36 - t;
      if (w > 2147483647) { throw new Error('Invalid A-label'); }
    }
    bias = adapt(i - old, out.length + 1, old === 0);
    n += Math.floor(i / (out.length + 1));
    if (n > 1114111 || (n >= 55296 && n <= 57343)) { throw new Error('Invalid A-label scalar'); }
    i %= out.length + 1;
    out.splice(i++, 0, n);
  }
  return out.map((v: number): string => String.fromCodePoint(v)).join('');
}

function encodeLabel(label: string): string {
  const cps: number[] = [];
  let basic: string = '';
  for (const c of label) {
    const cp: number = c.codePointAt(0) ?? 0;
    cps.push(cp);
    if (cp < 128) { basic += c; }
  }
  if (cps.length > 63 || cps.length === 0) { throw new Error('Invalid label length'); }
  if (basic.length === cps.length) { return basic; }
  let out: string = 'xn--' + basic + (basic.length ? '-' : '');
  let h: number = basic.length;
  let delta: number = 0;
  let n: number = 128;
  let bias: number = 72;
  while (h < cps.length) {
    let next: number = 1114112;
    for (const cp of cps) { if (cp >= n && cp < next) { next = cp; } }
    delta += (next - n) * (h + 1);
    n = next;
    for (const cp of cps) {
      if (cp < n) { delta++; }
      if (cp !== n) { continue; }
      let q: number = delta;
      for (let k: number = 36; ; k += 36) {
        const t: number = Math.max(1, Math.min(k - bias, 26));
        if (q < t) { break; }
        out += digits[t + (q - t) % (36 - t)];
        q = Math.floor((q - t) / (36 - t));
      }
      out += digits[q];
      bias = adapt(delta, h + 1, h === basic.length);
      delta = 0;
      h++;
    }
    n++;
    delta++;
  }
  if (out.length > 63) { throw new Error('Invalid encoded label length'); }
  return out;
}

export function asciiHostname(input: string): string {
  let host: string;
  if (/^[a-zA-Z0-9._-]+$/.test(input)) {
    host = input.toLowerCase();
  } else {
    let value: string = '';
    for (const c of input) { value += mapped(c.codePointAt(0) ?? 0); }
    host = value.normalize('NFC');
  }
  const labels: string[] = host.split('.');
  const last: number = labels.length - 1;
  for (let i: number = 0; i <= last; i++) {
    if (i > 0 && i === last && labels[i] === '') { continue; }
    const decoded: string = decodeLabel(labels[i]);
    if (decoded.normalize('NFC') !== decoded) { throw new Error('Noncanonical A-label'); }
    labels[i] = encodeLabel(decoded);
  }
  const result: string = labels.join('.');
  if (result.length > 253 || /[^!-~]|[ #%/:?@\[\\\]]/.test(result)) { throw new Error('Invalid host'); }
  return result;
}
