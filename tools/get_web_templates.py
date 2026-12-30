#!/usr/bin/env python3
"""Fetch only the Web export templates (about 20 MB) out of Godot's 1.3 GB template archive."""
import io, os, sys, urllib.request, zipfile
VERSION = "4.8"
URL = f"https://github.com/godotengine/godot/releases/download/{VERSION}-stable/Godot_v{VERSION}-stable_export_templates.tpz"
OUT = os.path.expanduser(f"~/.local/share/godot/export_templates/{VERSION}.stable")
WANT = ["web_nothreads_release.zip", "web_nothreads_debug.zip", "version.txt"]
class Remote(io.RawIOBase):
    """A read-only file over HTTP range requests."""
    def __init__(self, url):
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD")) as r: self.url, self.size = r.url, int(r.headers["Content-Length"])
        self.pos = 0
    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.pos
    def seek(self, n, whence=0): self.pos = [0, self.pos, self.size][whence] + n; return self.pos
    def readinto(self, b):
        if self.pos >= self.size or not len(b): return 0
        end = min(self.pos + len(b), self.size) - 1
        with urllib.request.urlopen(urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})) as r:
            if r.status != 206: sys.exit("The server does not support partial downloads.")
            d = r.read()
        b[:len(d)] = d; self.pos += len(d); return len(d)
if all(os.path.exists(os.path.join(OUT, w)) for w in WANT): sys.exit(0)
os.makedirs(OUT, exist_ok=True)
with zipfile.ZipFile(io.BufferedReader(Remote(URL), 1 << 22)) as z:   # zipfile checks each file's CRC.
    for w in WANT:
        with z.open("templates/" + w) as f: d = f.read()
        with open(os.path.join(OUT, w + ".part"), "wb") as f: f.write(d)
        os.replace(os.path.join(OUT, w + ".part"), os.path.join(OUT, w)); print(w, len(d) // 1024, "KB")
