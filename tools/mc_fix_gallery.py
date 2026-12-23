"""Build a local comparison without copying or recompressing game captures."""
from pathlib import Path
from html import escape

cache = Path('.mc-cache')
order = [2, 3, 1, 4, 8, 7, 5, 6, 9]
html = ['''<!doctype html><meta charset="utf-8"><title>Monte Carlo · Fix pass 2</title>
<style>body{background:#14191e;color:white;font:16px system-ui;margin:2vw}
nav{position:sticky;top:0;background:#14191e;padding:1em 0}
a{color:#bcdeff;margin-right:1em}img{width:100%}section{display:grid;grid-template-columns:1fr 1fr;gap:1em}
h2{scroll-margin-top:4em}small{color:#bad2dd}</style>
<h1>Monte Carlo · Fix pass 2</h1><nav>''']
html.extend(f'<a href="#mc{i}">MC{i}</a>' for i in order)
html.append('</nav>Click a frame for its full resolution. MC2 pairs show the earlier pass on the left.')
for i in order:
    frames = sorted((cache / 'after' / f'MC{i}').glob('*.jpg'))
    assert len(frames) == (36 if i == 2 else 8), (i, len(frames))
    html.append(f'<h2 id="mc{i}">MC{i}</h2>')
    for frame in frames:
        html.append(f'<h3>{escape(frame.stem.replace("_"," "))}</h3><section>')
        old = cache / 'before' / frame.name
        for label, path in [('Pass 2',old), ('Current',frame)]:
            if path == old and (i != 2 or not path.exists()):
                continue
            url = escape(str(path.relative_to(cache)))
            html.append(f'<div><small>{label}</small><a href="{url}"><img loading="lazy" src="{url}"></a></div>')
        html.append('</section>')
(cache/'fix2.html').write_text('\n'.join(html))
