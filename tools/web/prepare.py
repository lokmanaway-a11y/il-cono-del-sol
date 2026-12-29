"""Personnalise la page de démarrage et prépare le contenu servi en gzip."""
import gzip
import shutil
import sys
from pathlib import Path
src, dest = map(Path, sys.argv[1:])
dest.mkdir(parents=True, exist_ok=True)
shell = (src/"index.html").read_text()
shell = shell.replace('lang="en"','lang="fr"').replace("</head>", """<style>
#status{background:linear-gradient(90deg,rgba(8,10,23,.95),rgba(8,10,23,.32)),url('cover.png') center / cover;align-items:flex-start;color:#fff4d6;font:700 15px Arial}
#status-splash{display:none}
#status-progress{position:static;width:min(52vw,490px);height:6px;margin:26px 8vw;accent-color:#ff442a}
#banner{margin-left:8vw;letter-spacing:.25em}
#banner strong{display:block;font:italic 1000 clamp(42px,8vw,116px)/.87 Arial;letter-spacing:-.06em;transform:rotate(-3deg);margin:38px 0}
#banner small{letter-spacing:.12em;color:#ffce80}
</style><script src="browser.js"></script></head>""").replace('<div id="status">','''<div id="status"><div id="banner">KASUMI　/　18 H 04<strong>IL CONO<br>DEL SOL</strong><small>CHARGEMENT DU JEU</small></div>''')
(src/"index.html").write_text(shell)
shutil.copy("art/cover.png", dest/"cover.png")
shutil.copy("tools/web/browser.js", src/"browser.js")
for f in src.glob("*.js"):
    (dest/(f.name+".gz")).write_bytes(gzip.compress(f.read_bytes(),6,mtime=0))
for name in ["index.wasm","index.pck"]:
    (dest/(name+".gz")).write_bytes(gzip.compress((src/name).read_bytes(),6,mtime=0))
for name in ["index.html","index.png","index.icon.png","index.apple-touch-icon.png"]:
    shutil.copy(src/name,dest/name)
