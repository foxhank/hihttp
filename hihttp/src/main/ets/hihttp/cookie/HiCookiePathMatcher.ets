export class HiCookiePathMatcher {
  static matches(cookiePath: string, requestPath: string): boolean {
    if (requestPath === cookiePath) {
      return true;
    }

    if (requestPath.startsWith(cookiePath)) {
      if (cookiePath.endsWith('/')) {
        return true;
      }
      if (requestPath.charAt(cookiePath.length) === '/') {
        return true;
      }
    }

    return false;
  }

  static defaultPath(requestPath: string): string {
    if (requestPath.length === 0 || requestPath.charAt(0) !== '/') {
      return '/';
    }

    const lastSlash: number = requestPath.lastIndexOf('/');
    if (lastSlash === 0) {
      return '/';
    }

    return requestPath.substring(0, lastSlash);
  }
}
