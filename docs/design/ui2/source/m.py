I={ # own 24-grid line icons
'select':'<path d="M6 3l12 9-5.5 1 3 6-2.6 1.2-3-6L6 18z"/>','road':'<path d="M8 3L4 21M16 3l4 18M12 4v3M12 10v3M12 16v4"/>',
'zones':'<path d="M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z"/>','util':'<path d="M13 2L5 13h6l-1 9 8-11h-6z"/>',
'serv':'<circle cx="12" cy="12" r="9"/><path d="M12 8v8M8 12h8"/>','bus':'<rect x="5" y="4" width="14" height="13" rx="3"/><path d="M5 11h14M8 17v3M16 17v3"/>',
'park':'<circle cx="12" cy="9" r="6"/><path d="M12 15v6M8 21h8"/>','star':'<path d="M12 3l2.7 5.8 6.3.8-4.6 4.4 1.2 6.3-5.6-3.1-5.6 3.1 1.2-6.3L3 9.6l6.3-.8z"/>',
'bull':'<path d="M3 17h13v3H3zM6 17v-6h6l3 6M17 8v12h4"/>','hall':'<path d="M3 9l9-5 9 5zM5 10v8M10 10v8M14 10v8M19 10v8M3 20h18"/>',
'graph':'<path d="M4 4v16h16M7 15l4-5 3 3 5-7"/>','globe':'<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c4 5 4 13 0 18M12 3c-4 5-4 13 0 18"/>',
'menu':'<path d="M4 7h16M4 12h16M4 17h16"/>','x':'<path d="M6 6l12 12M18 6L6 18"/>','pause':'<path d="M9 6v12M15 6v12"/>','play':'<path d="M8 5l11 7-11 7z"/>','fast':'<path d="M4 6l8 6-8 6zM13 6l8 6-8 6z"/>',
'sun':'<circle cx="12" cy="12" r="4"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2"/>','bulb':'<path d="M9 18h6M10 21h4M8.5 15c-2-1.5-3-3.500-3-5.500a6.500 6.500 0 0113 0c0 2-1 4-3 5.500z"/>',
'undo':'<path d="M9 7L4 12l5 5M4 12h11a5 5 0 015 5"/>','layers':'<path d="M12 3l9 5-9 5-9-5zM3 13l9 5 9-5"/>','home':'<path d="M4 11l8-7 8 7M6 10v10h12V10"/>',
'arrow':'<path d="M5 12h14M13 6l6 6-6 6"/>','plus':'<path d="M12 5v14M5 12h14"/>','drop':'<path d="M12 3c4 5 6 8 6 11a6 6 0 01-12 0c0-3 2-6 6-11z"/>','check':'<path d="M5 12.500l4.500 4.500L19 7"/>','gear':'<circle cx="12" cy="12" r="3"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.600 5.600l2.200 2.200M16.200 16.200l2.200 2.200M18.400 5.600l-2.200 2.200M7.800 16.200l-2.200 2.200"/>'}
def i(n,s=24,c='currentColor'): return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{I[n]}</svg>'
CSS='''@font-face{font-family:F;src:url(figtree.ttf);font-weight:300 900}
*{box-sizing:border-box;margin:0;padding:0}body{width:1366px;height:768px;overflow:hidden;font-family:F;color:#142033;font-size:14px;position:relative}
.bg{position:absolute;inset:0;width:1366px;height:768px;object-fit:cover}
.g{position:absolute;background:rgba(248,250,253,.86);backdrop-filter:blur(22px) saturate(1.3);border:1px solid rgba(255,255,255,.9);border-radius:18px;box-shadow:0 12px 32px rgba(14,28,52,.22),0 2px 6px rgba(14,28,52,.10)}
.r{display:flex;align-items:center}.c{display:flex;flex-direction:column}.q{color:#56667e}.a{color:#2f5bea}.ok{color:#177a4f}.bad{color:#b8401a}
b,.b{font-weight:700}.h1{font-size:40px;font-weight:800;letter-spacing:-.02em;line-height:1.05}.h2{font-size:22px;font-weight:800;letter-spacing:-.01em}.h3{font-size:16px;font-weight:700}.s{font-size:12.5px}
.ib{width:40px;height:40px;border-radius:12px;display:flex;align-items:center;justify-content:center}.on{background:#2f5bea;color:#fff}.soft{background:rgba(20,32,51,.07)}
.sep{width:1px;align-self:stretch;background:rgba(20,32,51,.12)}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;height:40px;padding:0 18px;border-radius:12px;font-weight:700;background:rgba(20,32,51,.07)}.pri{background:#2f5bea;color:#fff}
.dock{left:50%;transform:translateX(-50%);bottom:14px;display:flex;padding:8px;gap:2px;white-space:nowrap}
.t{width:82px;height:62px;border-radius:12px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:13px;font-weight:600}.t.hov{background:rgba(47,91,234,.12);color:#2f5bea;transform:translateY(-3px)}
.bar{height:6px;border-radius:3px;background:rgba(20,32,51,.1);overflow:hidden}.bar i{display:block;height:6px;border-radius:3px;background:#2f5bea}
.dm{width:74px}.dm .bar{margin-top:5px}
'''
def hud(active='Select',hov='Parks',clean=False):
    tools=[('Select','select'),('Roads','road'),('Zones','zones'),('Utilities','util'),('Services','serv'),('Transport','bus'),('Parks','park'),('Landmarks','star'),('Bulldoze','bull')]
    d=''.join(f'<div class="t {"on" if n==active else "hov" if n==hov else ""}">{i(k,28)}{n}</div>' for n,k in tools)
    top=f'''<div class="g r" style="left:14px;top:14px;height:64px;padding:0 18px;gap:18px">
<div><div class="h3">Riverbend</div><div class="s q">19,408 people</div></div><div class="sep" style="margin:14px 0"></div>
<div><div class="h3">$57,915</div><div class="s ok b">+$10,268 a month</div></div></div>
<div class="g r" style="left:50%;transform:translateX(-50%);top:14px;height:52px;white-space:nowrap;padding:0 8px 0 18px;gap:12px"><div style="width:74px"><div class="b">1 Jan</div><div class="s q" style="line-height:1">Year 11</div></div>
<div class="ib" style="width:34px;height:34px">{i("pause",18)}</div><div class="ib on" style="width:34px;height:34px">{i("play",18)}</div><div class="ib" style="width:34px;height:34px">{i("fast",18)}</div><div class="sep" style="margin:12px 0"></div><div class="r q" style="gap:6px;padding-right:8px">{i("sun",18)}1°C</div></div>
<div class="g r" style="right:14px;top:14px;height:64px;padding:0 6px;gap:2px">'''+''.join(f'<div class="t" style="width:68px;height:52px;font-size:12px">{i(k,22)}{n}</div>' for k,n in [('hall','City Hall'),('graph','Graphs'),('globe','World'),('menu','Menu')])+'</div>'
    if clean: return f'<div class="g dock">{d}</div>'+top
    return top+f'''<div class="g r" style="left:14px;top:88px;height:58px;padding:0 16px;gap:14px"><div class="s q b">City<br>wants</div>'''+''.join(f'<div class="dm"><div class="s b">{n}</div><div class="bar"><i style="width:{v}%;background:{c}"></i></div></div>' for n,v,c in [("Homes",72,"#2e9e57"),("Shops",35,"#2f7de1"),("Industry",54,"#c98a10")])+f'''</div>
<div class="g r" style="left:14px;top:158px;height:44px;padding:0 16px 0 12px;gap:8px">{i("bulb",20,"#2f5bea")}<b>3 tips from your advisers</b></div>
<div class="g dock">{d}</div>
<div class="g r" style="left:14px;bottom:14px;height:62px;padding:8px;gap:4px"><div class="t" style="width:62px;height:46px">{i("layers",24)}Map</div></div>
<div class="g r" style="right:14px;bottom:14px;height:62px;padding:8px;gap:4px"><div class="t" style="width:62px;height:46px">{i("undo",24)}Undo</div></div>'''
def page(body,bg='city.png',extra=''): return f'<!doctype html><meta charset="utf-8"><style>{CSS}{extra}</style><img class="bg" src="{bg}">{body}'
S={}
S['main']=page(hud()+f'<div class="g" style="left:840px;bottom:106px;padding:10px 14px;border-radius:12px"><b>Parks</b> <span class="q">make homes nearby worth more · press 7</span></div>')
# build menu
cards=[('police_station','Police Station','$1,200','sel'),('police_hq','Police HQ','$6,500',''),('fire_station','Fire Station','$1,200','hov'),('fire_hq','Large Fire Station','$6,000',''),('health_clinic','Clinic','$1,500',''),('hospital','Hospital','$12,000','lock')]
cd=''.join(f'<div class="card {s}"><div class="pic"><img src="{f}.png"></div><div style="padding:8px 10px"><div class="b" style="font-size:13px;white-space:nowrap">{n}</div><div class="s q">{"At 25,000 people" if s=="lock" else p}</div></div></div>' for f,n,p,s in cards)
tabs=''.join(f'<div class="btn {"pri" if k==0 else ""}" style="height:34px;padding:0 14px">{n}</div>' for k,n in enumerate(['Safety and health','Schools','Rubbish','Housing']))
tray=f'''<div class="g" style="left:203px;bottom:104px;width:960px;padding:16px"><div class="r" style="gap:8px;margin-bottom:14px"><div class="h2" style="margin-right:12px">Services</div>{tabs}<div style="flex:1"></div><div class="ib soft">{i("x",18)}</div></div>
<div class="r" style="gap:14px;align-items:stretch"><div style="display:grid;grid-template-columns:repeat(3,206px);gap:10px">{cd}</div>
<div class="c" style="flex:1;border-left:1px solid rgba(20,32,51,.12);padding-left:16px;gap:10px"><div class="h2">Fire Station</div><div class="q">Puts out fires in the streets around it.</div>
<div class="r" style="justify-content:space-between"><span class="q">To build</span><b>$1,200</b></div><div class="r" style="justify-content:space-between"><span class="q">Each month</span><b>$90</b></div>
<div class="r" style="justify-content:space-between"><span class="q">Reaches</span><b>About 6 blocks</b></div><div style="flex:1"></div><div class="s q">Place it next to a road. The blue circle shows what it will reach.</div></div></div></div>'''
S['build']=page(hud('Services','',True)+tray,extra='.card{border-radius:14px;background:#fff;border:2px solid transparent;overflow:hidden}.card .pic{height:92px;background:linear-gradient(#dbe8fb,#eef4fd);display:flex;justify-content:center}.card img{height:92px;width:100%;object-fit:contain}.card.sel{border-color:#2f5bea}.card.hov{transform:translateY(-4px);box-shadow:0 10px 20px rgba(14,28,52,.2);border-color:rgba(47,91,234,.45)}.card.lock img{filter:grayscale(1);opacity:.45}')
# city hall
nav=''.join(f'<div class="r" style="height:42px;padding:0 12px;border-radius:12px;gap:10px;font-weight:700;{"background:#2f5bea;color:#fff" if k==0 else ""}">{i(ic,20)}{n}</div>' for k,(n,ic) in enumerate([('Money','graph'),('Services','serv'),('City rules','check'),('Neighbours','globe'),('Homes and land','home'),('Projects and goals','star')]))
def rows(l,c): return ''.join(f'<div style="margin-bottom:12px"><div class="r" style="justify-content:space-between;margin-bottom:5px"><span>{n}</span><b>${v:,}</b></div><div class="bar"><i style="width:{int(v/55000*100)}%;background:{c}"></i></div></div>' for n,v in l)
def tax(n,c,v,br): return f'<div style="margin-bottom:20px"><div class="r" style="justify-content:space-between"><b style="color:{c}">{n}</b><span class="h2">9%</span></div><div style="height:6px;border-radius:3px;background:rgba(20,32,51,.1);position:relative;margin:8px 0"><div style="width:45%;height:6px;border-radius:3px;background:{c}"></div><div style="position:absolute;left:43%;top:-6px;width:18px;height:18px;border-radius:9px;background:#fff;border:3px solid {c}"></div></div><div class="s q">Brings in ${br:,} a month</div></div>'
hall=f'''<div style="position:absolute;inset:0;background:rgba(14,28,52,.28)"></div><div class="g" style="left:123px;top:74px;width:1120px;height:620px;display:flex;overflow:hidden;background:rgba(248,250,253,.95)">
<div class="c" style="width:240px;padding:20px 14px;gap:4px;border-right:1px solid rgba(20,32,51,.1)"><div class="h2" style="padding:0 12px 14px">City Hall</div>{nav}</div>
<div style="flex:1;padding:24px 28px"><div class="r" style="justify-content:space-between;align-items:flex-start"><div><div class="q">Last month you earned</div><div class="h1 ok">+$10,268</div><div class="q">$60,485 came in and $50,217 went out. At this rate: $181,131 more in a year.</div></div><div class="ib soft">{i("x",18)}</div></div>
<div class="r" style="align-items:flex-start;gap:32px;margin-top:24px">
<div style="width:232px"><div class="h3" style="margin-bottom:14px">Money in</div>{rows([("Taxes",54974),("Specialities",5511)],"#177a4f")}<div class="s q">5 other sources brought nothing</div></div>
<div style="width:232px"><div class="h3" style="margin-bottom:14px">Money out</div>{rows([("Running the services",25261),("City staff",23280),("Deals with neighbours",1676)],"#b8401a")}<div class="s q">4 other costs were nothing</div></div>
<div style="flex:1;background:#fff;border-radius:16px;padding:18px 20px"><div class="h3">Taxes</div><div class="s q" style="margin:2px 0 16px">Up to 10% nobody minds.</div>{tax("Homes","#2e9e57",9,33860)}{tax("Shops","#2f7de1",9,8343)}{tax("Industry","#c98a10",9,12770)}<div class="a b r" style="gap:6px">Set each wealth level{i("arrow",18)}</div></div></div></div></div>'''
S['hall']=page(hud('Select','',True)+hall)
# building
def meter(n,word,v,c): return f'<div><div class="r" style="justify-content:space-between;margin-bottom:5px"><span>{n}</span><b>{word}</b></div><div class="bar"><i style="width:{v}%;background:{c}"></i></div></div>'
bw=f'''<div style="position:absolute;left:640px;top:330px;width:96px;height:96px;border-radius:50%;border:3px solid #2f5bea;background:rgba(47,91,234,.14);box-shadow:0 0 0 3px #fff"></div>
<div class="g" style="right:14px;top:90px;width:360px;overflow:hidden"><div style="height:150px;overflow:hidden;position:relative"><img src="hero.png" style="position:absolute;left:-640px;top:-70px;width:1366px"></div>
<div class="c" style="padding:16px 18px 18px;gap:14px"><div class="r" style="justify-content:space-between"><div><div class="h2">Office House</div><div class="q">Shops and offices · 50 jobs</div></div><div class="ib soft">{i("x",18)}</div></div>
<div class="r" style="gap:10px;background:#e3f4ec;border-radius:12px;padding:10px 12px" >{i("check",20,"#177a4f")}<b class="ok">Doing well</b><span class="q">People want to stay.</span></div>
{meter("How good this place is","63 of 100",63,"#177a4f")}{meter("Land value","66 of 100",66,"#2f5bea")}
<div class="r" style="gap:8px">'''+''.join(f'<div class="r soft b" style="gap:6px;border-radius:10px;padding:7px 10px">{i(k,16,"#177a4f")}{n}</div>' for k,n in [('util','Power'),('drop','Water'),('check','School')])+f'''</div>
<div><div class="h3" style="margin-bottom:8px">What would make it better</div>
<div class="r" style="justify-content:space-between;margin-bottom:8px"><div><b>Crime is noticeable</b><div class="s q">A police station nearby helps.</div></div><div class="btn pri" style="height:34px;padding:0 12px">Build one</div></div>
<div class="r" style="justify-content:space-between"><div><b>Some rubbish in the street</b><div class="s q">Add a recycling centre.</div></div><div class="btn" style="height:34px;padding:0 12px">Show me</div></div></div></div></div>'''
S['building']=page(hud('Select','',True)+bw)
# start
links=''.join(f'<div class="r" style="height:48px;gap:12px;padding:0 14px;border-radius:12px;font-weight:700;font-size:16px;{"background:rgba(47,91,234,.12);color:#2f5bea" if k==1 else ""}">{i(ic,22)}{n}</div>' for k,(n,ic) in enumerate([('New city','plus'),('Load a city','layers'),('Settings','gear'),('Help and controls','bulb'),('Mods','zones'),('AI player','select')]))
st=f'''<div class="g c" style="left:40px;top:40px;width:380px;height:688px;padding:30px 26px;border-radius:24px">
<div class="h1" style="font-size:52px">Syncity</div><div class="q" style="font-size:18px;margin-bottom:22px">Unlimited</div>
<div style="border-radius:16px;overflow:hidden;background:#fff;box-shadow:0 6px 16px rgba(14,28,52,.14)"><div style="height:130px;overflow:hidden"><img src="hero.png" style="width:100%;margin-top:-60px"></div><div class="r" style="padding:12px 14px;justify-content:space-between"><div><div class="h3">Riverbend</div><div class="s q">19,408 people · Year 11</div></div><div class="btn pri">{i("play",16)}Continue</div></div></div>
<div class="c" style="margin-top:14px">{links}</div><div style="flex:1"></div><div class="r q" style="justify-content:space-between"><span class="b">Quit</span><span class="s">Version 1.0.0</span></div></div>
<div class="g r" style="right:24px;bottom:24px;padding:10px 12px 10px 16px;gap:14px;border-radius:14px"><span>The game didn't close properly last time. Your city is safe.</span><b class="a">Show report</b>{i("x",16)}</div>'''
S['start']=page(st,'hero.png')
for k,v in S.items(): open(k+'.html','w').write(v)
