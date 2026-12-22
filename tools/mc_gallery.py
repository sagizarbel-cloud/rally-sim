"""Make a local contact sheet. Open any capture at its original resolution."""
from pathlib import Path
from html import escape
root=Path('.mc-cache')
def views(phase):
    log=root/(phase+'.log')
    rows={}
    if log.exists():
        for line in log.read_text().splitlines():
            if line.startswith('VIEW '):
                _,_,key,cost,count,_=line.split()
                rows[key]=f'{cost} · {int(count):,} triangles'
    return rows
old,trial=views('old'),views('pilot')
html=['''<!doctype html><html lang="en"><meta charset="utf-8"><title>MC2 · Col de Turini</title>
<style>
body{background:#131b22;color:#ebeff3;font:16px system-ui;margin:4vw}h1{font-size:clamp(2rem,5vw,4rem);margin:5px 0}
p{max-width:78ch;color:#becad4}h2{padding-top:2rem;border-top:1px solid #47525a}h3{color:#94d6cf}
section{display:flex;gap:12px}figure{margin:0;width:50%}img{width:100%}figcaption{padding:6px 0 14px}
a{color:#96dfd6}header{position:sticky;top:0;background:#131b22;padding:10px 0;z-index:1}
</style><header>MC2 &nbsp; / &nbsp; <a href="#pilot">300 m trial</a> &nbsp; · &nbsp; <a href="#hot">Reported locations</a> &nbsp; · &nbsp; <a href="#route">Every 500 m</a></header>
<h1>Col de Turini</h1><p>Matched car poses on the original survey. Click either frame to enlarge. The elevated view is a separate camera looking northeast. The driver at 5.91 km looks into the inside of the bend.</p>''']
def row(key,pilot=False):
    title='Mountain view' if key=='horizon' else f'{int(key)/1000:.3f} km'
    html.append(f'<h3>{title}</h3><section>')
    for tag,caption,label in [('before','Merged baseline',old),('pilot','300 m trial',trial) if pilot else ('after','Full MC2',{})]:
        file=tag+'/'+key+'.png'
        assert (root/file).exists(),file
        metric=escape(label.get(key,'')) if pilot and key!='horizon' else ''
        html.append(f'<figure><figcaption>{caption} &nbsp; {metric}</figcaption><a href="{file}"><img loading="lazy" alt="{title} {caption}" src="{file}"></a></figure>')
    html.append('</section>')
html.append('<h2 id="pilot">300 m trial</h2><p>Uncapped, 1280 × 720, 80 frames per cockpit pose. These are static comparisons. The driving benchmark runs separately in fullscreen.</p>')
for key in ['5750','5825','5910','5975','6050','horizon']:row(key,True)
html.append('<h2 id="hot">Reported locations and col</h2>')
for key in ['0930','1320','1430','4340','5750','5825','5910','5975','6050','horizon']:row(key)
html.append('<h2 id="route">Driver survey</h2>')
for i in range(0,6100,500):row(f'{i:04d}')
(root/'mc2.html').write_text('\n'.join(html)+'</html>')
