import okhttp3.*; import okio.Buffer; import java.util.function.Supplier;
class UrlContractProbe {
 static HttpUrl url(String s){return HttpUrl.get(s);}
 static HttpUrl.Builder b(){return url("https://example.org/").newBuilder();}
 static void test(String id,Supplier<Object> f){try{System.out.println(id+" "+f.get());}catch(Exception e){System.out.println(id+" !"+e.getClass().getSimpleName());}}
 static String wire(FormBody f){Buffer b=new Buffer();try{f.writeTo(b);}catch(java.io.IOException e){throw new RuntimeException(e);}return b.readUtf8()+" len="+f.contentLength();}
 public static void main(String[] args){
 test("control",()->wire(new FormBody.Builder().add("a b","c+d").build()));
 test("form",()->wire(new FormBody.Builder().add("dir","a\\b").build()));
 test("badUtf8",()->Integer.toHexString(new FormBody.Builder().addEncoded("x","%C3%28").build().value(0).codePointAt(0))+" / "+new FormBody.Builder().addEncoded("x","%C3%28").build().value(0).length());
 test("index",()->new FormBody.Builder().build().encodedName(0));
 test("qs",()->{HttpUrl u=b().addQueryParameter("q","a+b&c=d").build();return u+" size="+u.querySize()+" q="+u.queryParameter("q");});
 test("qe",()->b().addEncodedQueryParameter("q","a%2Bb&c=d").build());
 test("rmseg",()->url("https://example.org/a%2Fb/tail").newBuilder().removePathSegment(1).build());
 test("dot",()->url("https://example.org/a/%2e%2e/b"));
 test("rootseg",()->b().setPathSegment(0,"a/b").build());
 test("addseg",()->b().addPathSegment("a\\b").build());
 test("empty",()->{HttpUrl u=url("https://example.org/?#");return u+" size="+u.querySize();});
 test("flag",()->{HttpUrl u=url("https://example.org/?flag&flag=");return "["+u.queryParameterValue(0)+"]["+u.queryParameterValue(1)+"]";});
 test("resolve",()->url("https://example.org/docs/item?v=1").resolve("//example.net?x=1"));
 test("clear",()->url("https://example.org/docs/item?v=1").resolve("?"));
 test("idn",()->url("https://bücher.example/"));
 test("ipv6",()->url("http://[0:0:0:0:0:0:0:1]/").host());
 test("scheme",()->HttpUrl.parse("ftp://example.org/file"));
 test("cp",()->url("https://example.org/𠀀"));
 }
}