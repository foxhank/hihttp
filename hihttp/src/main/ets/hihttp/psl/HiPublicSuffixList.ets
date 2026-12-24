import { HiPublicSuffixData } from './HiPublicSuffixData';

export class HiPublicSuffixList {
  private static instance: HiPublicSuffixList | undefined = undefined;

  static get DEFAULT(): HiPublicSuffixList {
    if (HiPublicSuffixList.instance === undefined) {
      HiPublicSuffixList.instance = new HiPublicSuffixList();
    }
    return HiPublicSuffixList.instance;
  }

  isPublicSuffix(domain: string): boolean {
    const lower: string = domain.toLowerCase();
    if (HiPublicSuffixList.binarySearch(HiPublicSuffixData.EXCEPTIONS, lower) >= 0) {
      return false;
    }
    if (HiPublicSuffixList.binarySearch(HiPublicSuffixData.EXACT_RULES, lower) >= 0) {
      return true;
    }
    for (let i: number = 0; i < HiPublicSuffixData.WILDCARD_RULES.length; i++) {
      const suffix: string = HiPublicSuffixData.WILDCARD_RULES[i];
      if (lower.endsWith('.' + suffix)) {
        return true;
      }
    }
    return false;
  }

  getEffectiveTldPlusOne(domain: string): string | undefined {
    const lower: string = domain.toLowerCase();
    const parts: string[] = lower.split('.');
    if (parts.length <= 1) {
      return undefined;
    }
    // 从左向右找到最短公共后缀的起点；未命中任何规则时按通配规则
    // 以最后一个标签为公共后缀（未知 TLD 的默认行为）
    let suffixStart: number = parts.length - 1;
    for (let i: number = 0; i < parts.length; i++) {
      const candidate: string = parts.slice(i).join('.');
      if (this.isPublicSuffix(candidate)) {
        suffixStart = i;
        break;
      }
    }
    if (suffixStart === 0) {
      return undefined;
    }
    return parts.slice(suffixStart - 1).join('.');
  }

  private static binarySearch(arr: string[], target: string): number {
    let lo: number = 0;
    let hi: number = arr.length - 1;
    while (lo <= hi) {
      const mid: number = (lo + hi) >>> 1;
      const midVal: string = arr[mid];
      if (midVal < target) {
        lo = mid + 1;
      } else if (midVal > target) {
        hi = mid - 1;
      } else {
        return mid;
      }
    }
    return -1;
  }
}
