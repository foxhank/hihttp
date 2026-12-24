const fs=require('node:fs'),path=require('node:path'),ts=require(process.argv[2]);
require.extensions['.ets']=(m,f)=>m._compile(ts.transpileModule(fs.readFileSync(f,'utf8'),{fileName:'input.ts',compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,f);
const root=path.resolve('hihttp/src/main/ets/hihttp');
const {HiUrl}=require(root+'/url/HiUrl.ets');
if (process.argv[3] === '--batch') {
  const decode = s => Buffer.from(s, 'base64').toString('utf16le');
  const lines = fs.readFileSync(0, 'ascii').trimEnd().split(String.fromCharCode(10));
  for (const line of lines) {
    if (!line) continue;
    const [kind, base, value] = line.split('	');
    const parsed = base === '-' ? HiUrl.parseOrNull(decode(value)) : HiUrl.parse(decode(base)).resolve(decode(value));
    const output = parsed == null ? undefined : kind === 'host' ? parsed.host : parsed.toString();
    console.log(output === undefined ? '-' : Buffer.from(output).toString('base64'));
  }
} else {
const url=s=>HiUrl.parse(s),b=()=>url("https://example.org/").newBuilder();
function test(k,f){try{console.log(k,String(f()))}catch(e){console.log(k,'!'+e.message)}}
test("qs",()=>{const u=b().addQueryParameter("q","a+b&c=d").build();return u+" size="+u.querySize()+" q="+u.queryParameter("q")});
test("qe",()=>b().addEncodedQueryParameter("q","a%2Bb&c=d").build());
test("rmseg",()=>url("https://example.org/a%2Fb/tail").newBuilder().removePathSegment(1).build());
test("dot",()=>url("https://example.org/a/%2e%2e/b"));
test("rootseg",()=>b().setPathSegment(0,"a/b").build());
test("addseg",()=>b().addPathSegment("a\\b").build());
test("empty",()=>{const u=url("https://example.org/?#");return u+" size="+u.querySize()});
test("flag",()=>{const u=url("https://example.org/?flag&flag=");return "["+u.queryParameterValue(0)+"]["+u.queryParameterValue(1)+"]"});
test("resolve",()=>url("https://example.org/docs/item?v=1").resolve("//example.net?x=1"));
test("clear",()=>url("https://example.org/docs/item?v=1").resolve("?"));
test("idn",()=>url("https://bücher.example/"));
test("ipv6",()=>url("http://[0:0:0:0:0:0:0:1]/").host);
test("scheme",()=>HiUrl.parseOrNull("ftp://example.org/file"));
test("cp",()=>url("https://example.org/𠀀"));
}
