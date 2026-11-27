"""Compress the single-thread WebAssembly and patch Godot's generated loader."""
from pathlib import Path
import gzip
import re
import shutil

dist = Path(__file__).resolve().parent.parent / "dist"
wasm = dist / "index.wasm"
compressed = wasm.with_suffix(".wasm.gz")
with wasm.open("rb") as source, compressed.open("wb") as output:
    with gzip.GzipFile(fileobj=output, mode="wb", compresslevel=7, mtime=0, filename="") as stream:
        shutil.copyfileobj(source, stream)

loader = dist / "index.js"
js = loader.read_text()
source_line = "return fetch(file).then(function (response) {"
assert js.count(source_line) == 1, "Unexpected Godot Web loader"
js = js.replace(source_line, """const wasm = raw && file.endsWith('.wasm');
		return fetch(wasm ? file + '.gz' : file).then(function (response) {""")
matching_line = "if (raw) {\n\t\t\t\treturn Promise.resolve(tr);"
assert js.count(matching_line) == 1, "Unexpected Godot Web response"
js = js.replace(matching_line, """if (wasm) {
				const body = tr.body.pipeThrough(new DecompressionStream('gzip'));
				return new Response(body, { headers: { 'Content-Type': 'application/wasm' } });
			}
			if (raw) {
				return Promise.resolve(tr);""")
loader.write_text(js)

index = dist / "index.html"
html, count = re.subn(r'("index\.wasm"\s*:\s*)\d+', lambda match: match[1] + str(compressed.stat().st_size), index.read_text())
assert count == 1, "Unexpected Godot Web file size declaration"
index.write_text(html)
wasm.unlink()
