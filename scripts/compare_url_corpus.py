"""Runs the official URL corpus against OkHttp's JVM binary and the project's pure URL classes."""
import argparse
import base64
import collections
import json
import os
import re
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("checkout", type=Path)
parser.add_argument("jars", type=Path)
parser.add_argument("typescript", type=Path)
parser.add_argument("--report", type=Path)
args = parser.parse_args()
resources = args.checkout / "okhttp/src/jvmTest/resources"
classpath = os.pathsep.join(str((args.jars / n).resolve()) for n in
                            ["okhttp-jvm-5.3.2.jar", "okio-jvm-3.16.4.jar", "kotlin-stdlib-2.2.21.jar"])
cases = []
for entry in json.loads((resources / "web-platform-test-toascii.json").read_text(encoding="utf-8")):
    if isinstance(entry, dict):
        cases.append(("host", None, "https://" + entry["input"] + "/"))

def unescape(s):
    esc = {"s": " ", "t": "\t", "n": "\n", "r": "\r", "f": "\f", "#": "#", "\\": "\\"}
    return re.sub(r"\\(u[0-9a-fA-F]{4}|.)", lambda m: chr(int(m[1][1:], 16)) if m[1][0] == "u" else esc[m[1]], s)

base = None
skipped = 0
for line in (resources / "web-platform-test-urltestdata.txt").read_text(encoding="utf-8").split("\n"):
    if not line or line.startswith("#"):
        continue
    parts = line.split(" ")
    if len(parts) > 1 and parts[1]:
        base = unescape(parts[1])
    if base != "about:blank" and not base.startswith(("https:", "http:")):
        skipped += 1
        continue
    cases.append(("url", None if base == "about:blank" else base, unescape(parts[0])))

def encode(v):
    return "-" if v is None else base64.b64encode(v.encode("utf-16-le", errors="surrogatepass")).decode("ascii")

wire = "".join(f"{kind}\t{encode(base)}\t{encode(value)}\n" for kind, base, value in cases)
def run(command):
    raw = subprocess.run(command, cwd=root, input=wire, encoding="ascii", stdout=subprocess.PIPE, check=True).stdout
    values = [None if s == "-" else base64.b64decode(s).decode("utf-8") for s in raw.splitlines()]
    if len(values) != len(cases):
        raise ValueError("Incomplete corpus result")
    return values

reference = run(["java", "-cp", classpath, "scripts/UrlCorpusReference.java"])
actual = run(["node", "scripts/url_contract_probe.cjs", str(args.typescript.resolve()), "--batch"])
errors = []
counts = collections.Counter()
for index, ((kind, base, value), expected, observed) in enumerate(zip(cases, reference, actual)):
    counts[(kind, expected == observed)] += 1
    if expected != observed:
        errors.append(dict(index=index, kind=kind, base=base, input=value, okhttp=expected, hihttp=observed))
for kind in ("host", "url"):
    print(f"{kind}: {counts[kind, True]} matches, {counts[kind, False]} differences")
print(f"{skipped} cases skipped: base is neither HTTP(S) nor about:blank")
if args.report:
    args.report.write_text(json.dumps(errors, indent=2, ensure_ascii=True) + "\n", encoding="utf-8")
raise SystemExit(bool(errors))
