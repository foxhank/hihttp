import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import okhttp3.HttpUrl;

class UrlCorpusReference {
  static String decode(String input) {
    byte[] raw = Base64.getDecoder().decode(input);
    char[] units = new char[raw.length / 2];
    for (int i = 0; i < units.length; i++) units[i] = (char)((raw[2*i] & 255) | (raw[2*i+1] & 255) << 8);
    return new String(units);
  }
  public static void main(String[] args) throws IOException {
    try (BufferedReader reader = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.US_ASCII))) {
      String row;
      while ((row = reader.readLine()) != null) {
        String[] fields = row.split("\\t", -1);
        String input = decode(fields[2]);
        HttpUrl url = fields[1].equals("-") ? HttpUrl.parse(input) : HttpUrl.get(decode(fields[1])).resolve(input);
        String value = url == null ? null : fields[0].equals("host") ? url.host() : url.toString();
        System.out.println(value == null ? "-" : Base64.getEncoder().encodeToString(value.getBytes(StandardCharsets.UTF_8)));
      }
    }
  }
}
