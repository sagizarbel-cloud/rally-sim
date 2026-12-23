"""Local visual survey index for the second Monte Carlo pass."""
from pathlib import Path
from re import findall
root=Path('.mc-cache')
titles={3:'Turini Descent',1:'La Bollene',4:'Moulinet',8:'Fontbelle',7:'Authon',5:'Sisteron',6:'Saint-Geniez',9:'Thoard'}
page=['''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Monte Carlo · Driver survey</title><style>
body{background:#10181d;color:#ebf0f4;margin:auto;max-width:1700px;padding:0 4vw 80px;font:16px system-ui}
h1{font-size:clamp(2em,6vw,5em);letter-spacing:-.055em;margin:.55em 0 .2em}
p{color:#bed1db;line-height:1.55;max-width:78ch}a{color:#a8dcd6}nav{background:#10181df5;position:sticky;top:0;display:flex;gap:1.5em;overflow-x:auto;padding:16px 0;border-bottom:1px solid #384851}
section{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,430px),1fr));gap:1.25rem}
figure{margin:0}img{width:100%;height:auto;display:block;background:#24313a}figcaption{padding:.5em 0}
h2{scroll-margin-top:4em;margin:2em 0 0;font-size:2em}small{color:#99b5be;font-size:.8em}</style>
<h1>Monte Carlo</h1><p>Eight sections in drive-review order. Select a frame to open the full 1280 × 720 capture.
Distances start at the timing gate. The bend, high point and horizon use elevated cameras. The remaining views use the cockpit.</p>''']
page.append('<nav>'+''.join(f'<a href="#mc{i}">MC{i}</a>' for i in titles)+'</nav>')
for i,title in titles.items():
    key='MC'+str(i)
    log=(root/'tests'/f'views{i}.log').read_text()
    poses=dict(findall('CAPTURE '+key+r' (\S+) (\d+)',log))
    assert {'bend','horizon','high','finish','eye-0000'}<=poses.keys()
    page.append(f'<h2 id="mc{i}">{key} &nbsp; {title}</h2><p><small>Launch with <code>-- --mc={i}</code> · {len(poses)} pictures</small></p><section>')
    for tag in sorted(poses,key=lambda k: (k in ['bend','high','horizon'],int(poses[k]))):
        file=f'views/{key}/{tag}.png'
        assert (root/file).stat().st_size>0
        caption='Driver' if tag.startswith('eye') else tag.capitalize()
        km=int(poses[tag])/1000
        page.append(f'<figure><a href="{file}"><img loading="lazy" width="1280" height="720" src="{file}" alt="{key} {caption} at {km:.3f} km"></a><figcaption>{caption} &nbsp; <small>{km:.3f} km</small></figcaption></figure>')
    page.append('</section>')
(root/'sections.html').write_text('\n'.join(page)+'</html>')
