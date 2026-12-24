import okhttp3.MediaType;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;

class OkHttpDeviceBaseline {
  public static void main(String[] args) throws Exception {
    String base = "http://127.0.0.1:18765";
    OkHttpClient client = new OkHttpClient();
    try {
      RequestBody body;
      try (Response source = client.newCall(new Request.Builder().url(base + "/license").build()).execute()) {
        if (source.code() != 200) throw new IllegalStateException("LICENSE: HTTP " + source.code());
        body = RequestBody.create(source.body().bytes(), MediaType.get("application/octet-stream"));
      }
      for (String path : new String[]{"/query", "/gzip", "/300", "/301", "/307", "/408", "/503", "/503-delay"}) {
        Request.Builder builder = new Request.Builder().url(base + path);
        if (path.equals("/query")) builder.query(body);
        else if (path.equals("/gzip")) builder.post(body).gzip();
        else builder.put(body);
        try (Response response = client.newCall(builder.build()).execute()) {
          int expected = path.equals("/408") ? 408 : path.startsWith("/503") ? 503 : 200;
          int prior = path.startsWith("/3") || path.equals("/408") || path.equals("/503") ?
              Integer.parseInt(path.substring(1)) : -1;
          Response previous = response.priorResponse();
          if (response.code() != expected || (previous == null ? -1 : previous.code()) != prior ||
              (previous != null && previous.priorResponse() != null)) {
            throw new IllegalStateException(path + ": HTTP " + response.code());
          }
          System.out.println(path + " PASS");
        }
      }
    } finally {
      client.connectionPool().evictAll();
      client.dispatcher().executorService().shutdown();
    }
  }
}
