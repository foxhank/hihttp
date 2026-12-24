// Host properties omit brackets; URL authorities and Host headers add them when serialized.
export function canonicalIpv6(input: string): string {
  const host: string = input.startsWith('[') && input.endsWith(']') ? input.slice(1, -1) : input;
  const groups: string[] = host.split('::');
  if (groups.length > 2) { throw new Error('Invalid IPv6 host'); }
  const left: number[] = ipv6Words(groups[0], groups.length === 1);
  const right: number[] = groups.length === 2 ? ipv6Words(groups[1], true) : [];
  const missing: number = 8 - left.length - right.length;
  if (groups.length === 1 ? missing !== 0 : missing < 1) { throw new Error('Invalid IPv6 host'); }
  const words: number[] = left.slice();
  for (let i: number = 0; i < missing; i++) { words.push(0); }
  for (const word of right) { words.push(word); }
  if (words.slice(0, 5).every((n: number): boolean => n === 0) && words[5] === 65535) {
    return [words[6] >> 8, words[6] & 255, words[7] >> 8, words[7] & 255].join('.');
  }
  let best: number = -1;
  let length: number = 1;
  for (let i: number = 0; i < words.length;) {
    if (words[i] !== 0) { i++; continue; }
    const start: number = i;
    while (i < words.length && words[i] === 0) { i++; }
    if (i - start > length) { best = start; length = i - start; }
  }
  const hex: string[] = words.map((n: number): string => n.toString(16));
  return best < 0 ? hex.join(':') : hex.slice(0, best).join(':') + '::' + hex.slice(best + length).join(':');
}

function ipv6Words(part: string, allowV4Tail: boolean): number[] {
  const result: number[] = [];
  if (part === '') { return result; }
  const pieces: string[] = part.split(':');
  for (let i: number = 0; i < pieces.length; i++) {
    const piece: string = pieces[i];
    if (/^[0-9a-fA-F]{1,4}$/.test(piece)) {
      result.push(parseInt(piece, 16));
    } else if (allowV4Tail && i + 1 === pieces.length) {
      const bytes: string[] = piece.split('.');
      if (bytes.length !== 4 || bytes.some((x: string): boolean =>
        !/^(0|[1-9][0-9]{0,2})$/.test(x) || Number(x) > 255)) { throw new Error('Invalid IPv6 host'); }
      result.push(Number(bytes[0]) * 256 + Number(bytes[1]), Number(bytes[2]) * 256 + Number(bytes[3]));
    } else { throw new Error('Invalid IPv6 host'); }
  }
  return result;
}
