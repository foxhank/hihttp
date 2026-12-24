import { HiHeaders } from '../headers/HiHeaders';

export class HiTrailersSource {
  private trailers: HiHeaders;
  private peeked: boolean = false;

  constructor(trailers: HiHeaders) {
    this.trailers = trailers;
  }

  get(): HiHeaders {
    this.peeked = true;
    return this.trailers;
  }

  peek(): HiHeaders {
    return this.trailers;
  }

  static readonly EMPTY: HiTrailersSource = new HiTrailersSource(HiHeaders.of([]));
}
