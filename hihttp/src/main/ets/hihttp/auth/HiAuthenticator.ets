import { HiRoute } from './HiRoute';
import { HiResponse } from '../response/HiResponse';
import { HiRequest } from '../request/HiRequest';

export interface HiAuthenticator {
  authenticate(route: HiRoute, response: HiResponse): HiRequest | undefined;
}

export class HiDefaultAuthenticator implements HiAuthenticator {
  authenticate(route: HiRoute, response: HiResponse): HiRequest | undefined {
    return undefined;
  }
}
