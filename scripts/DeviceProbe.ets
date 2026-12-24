import { HiHttpClient, HiHttpClientBuilder, HiMediaType, HiRequest, HiRequestBody, HiResponse } from 'hihttp';

const BASE: string = 'http://127.0.0.1:18765';

export async function runDeviceProbe(): Promise<string> {
  const client: HiHttpClient = new HiHttpClientBuilder().build();
  try {
    const source: HiResponse = await client.newCall(HiRequest.builder().urlString(BASE + '/license').build()).execute();
    let body: HiRequestBody;
    try {
      if (source.code !== 200 || source.body.contentLength() === 0) {
        throw new Error('LICENSE: HTTP ' + source.code);
      }
      body = HiRequestBody.create(HiMediaType.OCTET_STREAM, source.body.bytes());
    } finally {
      source.close();
    }

    const results: string[] = [];
    for (const path of ['/query', '/gzip', '/300', '/301', '/307', '/408', '/503', '/503-delay']) {
      try {
        const builder = HiRequest.builder().urlString(BASE + path);
        const request: HiRequest = path === '/query' ? builder.query(body).build() :
          path === '/gzip' ? builder.post(body).gzip().build() : builder.put(body).build();
        const response: HiResponse = await client.newCall(request).execute();
        try {
          const expected: number = path === '/408' ? 408 : path.startsWith('/503') ? 503 : 200;
          const prior: number | undefined = path.startsWith('/3') || path === '/408' || path === '/503' ?
            Number(path.substring(1)) : undefined;
          if (response.code !== expected || response.priorResponse?.code !== prior ||
            response.priorResponse?.priorResponse !== undefined) {
            results.push(path + ' FAIL: HTTP ' + response.code + ', prior=' + response.priorResponse?.code);
          } else {
            results.push(path + ' PASS');
          }
        } finally {
          response.close();
        }
      } catch (e) {
        results.push(path + ' FAIL: ' + (e as Error).message);
      }
    }
    return results.join('\n');
  } finally {
    client.close();
  }
}
