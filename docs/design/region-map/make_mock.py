import bpy, bmesh, numpy as np, sys, math, random, os
FONT=os.environ.get('MOCK_FONT','DejaVuSans-Bold.ttf')
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
from PIL import Image, ImageDraw, ImageFont

seed=int(sys.argv[1]); coast=sys.argv[2]; out=sys.argv[3]; res=int(sys.argv[4]); spp=int(sys.argv[5])
rng=np.random.default_rng(seed); R=random.Random(seed)
H=58.0; N=900; TEX=4096

def vnoise(x,y,s,off):
    g=np.random.default_rng(seed*1000+off).random((256,256))
    xs=x/s; ys=y/s; xi=np.floor(xs).astype(int); yi=np.floor(ys).astype(int)
    fx=xs-xi; fy=ys-yi; fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    a=g[xi%256,yi%256]; b=g[(xi+1)%256,yi%256]; c=g[xi%256,(yi+1)%256]; d=g[(xi+1)%256,(yi+1)%256]
    return a+(b-a)*fx+(c-a)*fy+(a-b-c+d)*fx*fy
def fbm(x,y,s,off,octs=5):
    t=0; amp=1; tot=0
    for o in range(octs):
        t=t+amp*vnoise(x,y,s/2**o,off+o); tot+=amp; amp*=.5
    return t/tot
def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0,1); return t*t*(3-2*t)

# distance inland from the coast edge (positive = land)
def coastdist(x,y):
    d={'W':x+H,'E':H-x,'S':y+H,'N':H-y}[coast]
    along= y if coast in 'WE' else x
    n=(fbm(along,along*0+3,34,10)-.5)*30 + (fbm(x,y,13,20)-.5)*15 + (fbm(x,y,4,30)-.5)*3
    return d-(19 if coast=="S" else 14)+n

# rivers: from the far side to the sea, meandering through the gaps
def make_river(base,k):
    t=np.linspace(-H-6,H+6,500)
    tilt=R.choice([-1,1])*R.uniform(.22,.55)
    w=base*.6+t*tilt+(fbm(t,t*0+k,30,40+k)-.5)*44+(fbm(t,t*0+k,9,50+k)-.5)*11
    if coast in 'SN':   # flows north-south
        return np.stack([w,t],1)
    return np.stack([t,w],1)
rivers=[make_river(R.choice([-14.5,14.5]),1)]
if R.random()<.7: rivers.append(make_river(-14.5 if rivers[0].mean(0).min()>-40 and R.random()<.5 else R.choice([14.5,30.0]),2))
def river_dist(x,y):
    d=np.full(x.shape,1e9); w=np.zeros(x.shape)
    for r in rivers:
        for a in range(0,len(r),2):
            px,py=r[a]
            dd=np.hypot(x-px,y-py)
            if coast=='S': down=(H-py)/(2*H)
            elif coast=='N': down=(py+H)/(2*H)
            elif coast=='W': down=(H-px)/(2*H)
            else: down=(px+H)/(2*H)
            width=.55+1.0*min(max(down,0),1)
            m=dd-width<d-w
            d=np.where(m,dd,d); w=np.where(m,width,w)
    return d-w
lakes=[(R.uniform(-40,40),R.uniform(-40,40),R.uniform(2.5,4)) for _ in range(2)]
def sdf(x,y,poly):
    d=np.full(np.shape(x),1e9); inside=np.zeros(np.shape(x),bool)
    n=len(poly)
    for k in range(n):
        ax,ay=poly[k]; bx,by=poly[(k+1)%n]
        ex,ey=bx-ax,by-ay
        t=np.clip(((x-ax)*ex+(y-ay)*ey)/(ex*ex+ey*ey),0,1)
        d=np.minimum(d,np.hypot(x-ax-ex*t,y-ay-ey*t))
        inside^=((ay>y)!=(by>y))&(x<ex*(y-ay)/(ey if ey!=0 else 1e-9)+ax)
    return np.where(inside,-d,d)
plots=[]
for size in [15,13,11.5,10,9,8.5,7.5,7,6.5]:
    for tries in range(1500):
        cx,cy=R.uniform(-45,45),R.uniform(-40,38)
        nv=R.randint(5,7); rot=R.uniform(0,math.pi); asp=R.uniform(.62,1.0)
        poly=[]
        for k in range(nv):
            a=(k+R.uniform(-.22,.22))*2*math.pi/nv
            rx=math.cos(a)*size*R.uniform(.82,1.12); ry=math.sin(a)*size*asp*R.uniform(.82,1.12)
            poly.append((cx+rx*math.cos(rot)-ry*math.sin(rot), cy+rx*math.sin(rot)+ry*math.cos(rot)))
        g=np.linspace(-size*1.2,size*1.2,48); A,B=np.meshgrid(g+cx,g+cy)
        ins=sdf(A,B,poly)<0
        if np.abs(A[ins]).max()>50 or B[ins].max()>41 or B[ins].min()<-48: continue
        if (coastdist(A[ins],B[ins])<1.5).mean()>.03: continue
        if (river_dist(A[ins],B[ins])<0).mean()>.06: continue
        near=sdf(A,B,poly)<4.5
        if any((sdf(A[near],B[near],p['poly'])<0).any() for p in plots): continue
        plots.append(dict(c=(cx,cy),poly=poly,size=size)); break
lakes=[l for l in lakes if all(float(sdf(np.float64(l[0]),np.float64(l[1]),p['poly']))>l[2]+1 for p in plots)]

def height(x,y,flat=True):
    cd=coastdist(x,y)
    far={'W':(x+H)/(2*H),'E':(H-x)/(2*H),'S':(y+H)/(2*H),'N':(H-y)/(2*H)}[coast]
    h=0.25+smooth(0,30,cd)*0.5+(fbm(x,y,20,60)-.45)*2.2*smooth(2,18,cd)
    # mountains: on the edges away from the sea
    edge=np.zeros(x.shape)
    for side in 'WESN':
        if side==coast: continue
        d={'W':x+H,'E':H-x,'S':y+H,'N':H-y}[side]
        strong = 1.0 if side==mside else .38
        if side=='S': strong*=.45
        edge=np.maximum(edge,strong*smooth(19,0,d+(fbm(x,y,16,70)-.5)*18))
    ridge=1-np.abs(fbm(x,y,11,80,6)*2-1)
    h=h+edge*(ridge**2.6)*13*smooth(0,14,cd)
    # a few hills inland
    hills=smooth(.62,.82,fbm(x,y,18,90))
    h=h+hills*3.2*(0.4+ridge**2)*smooth(4,14,cd)
    pm=np.zeros(x.shape)
    for p in plots:
        pm=np.maximum(pm,smooth(4,-.5,sdf(x,y,p['poly'])))
    if flat:
        h=h*(1-pm)+np.minimum(h,0.55+0.12*np.sin(x*.21)*np.cos(y*.17))*pm
    rd=river_dist(x,y)
    valley=smooth(5.5,0,rd)
    h=h*(1-valley*.9)+0.22*valley*.9
    h=np.where(rd<0,-0.35,h)
    for lx,ly,lr in lakes:
        d=np.hypot((x-lx)*1.25,(y-ly)*.8)+(fbm(x,y,4,95)-.5)*8
        m=smooth(lr+3,lr,d); h=h*(1-m)+0.2*m; h=np.where(d<lr,-0.3,h)
    h=np.where(cd<0, -0.12+cd*.12, np.where(cd<1.5, np.minimum(h,0.05+cd*.2), h))
    return h
mside={'W':'N','E':'N','S':'N','N':'W'}[coast] if R.random()<.55 else R.choice([s for s in 'WEN' if s!=coast])

xs=np.linspace(-H,H,N); X,Y=np.meshgrid(xs,xs)
Z=height(X,Y)
def Hat(x,y):
    fx=(x+H)/(2*H)*(N-1); fy=(y+H)/(2*H)*(N-1)
    i=np.clip(fx.astype(int) if hasattr(fx,'astype') else int(fx),0,N-2); j=np.clip(fy.astype(int) if hasattr(fy,'astype') else int(fy),0,N-2)
    tx=np.clip(fx-i,0,1); ty=np.clip(fy-j,0,1)
    return (Z[j,i]*(1-tx)+Z[j,i+1]*tx)*(1-ty)+(Z[j+1,i]*(1-tx)+Z[j+1,i+1]*tx)*ty

# ---- network: curved routes found over the land, avoiding city plots
import heapq
G=233; gs=np.linspace(-H,H,G); GX,GY=np.meshgrid(gs,gs)
plotd=np.full(GX.shape,1e9)
for p in plots: plotd=np.minimum(plotd,sdf(GX,GY,p['poly']))
gz=Z[np.ix_(np.linspace(0,N-1,G).astype(int),np.linspace(0,N-1,G).astype(int))]
cost=1+9*smooth(.35,.75,fbm(GX,GY,17,120,3))+np.maximum(gz-1.0,0)*5
cost+=np.where(plotd<1.6,250,0)+np.where(plotd<3,4,0)
cost+=np.where(gz<0,5,0)+np.where(coastdist(GX,GY)<1,600,0)
def route(a,goal):
    def ix(p): return (int(round((p[1]+H)/(2*H)*(G-1))), int(round((p[0]+H)/(2*H)*(G-1))))
    st=ix(a); dist={st:0}; prev={}; q=[(0,st)]
    while q:
        d,u=heapq.heappop(q)
        if d>dist[u]: continue
        if goal[u]: break
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1),(2,1),(1,2),(-2,1),(-1,2),(2,-1),(1,-2),(-2,-1),(-1,-2)):
            v=(u[0]+dy,u[1]+dx)
            if not(0<=v[0]<G and 0<=v[1]<G): continue
            nd=d+math.hypot(dx,dy)*cost[v]
            if nd<dist.get(v,1e18): dist[v]=nd; prev[v]=u; heapq.heappush(q,(nd,v))
    path=[u]
    while path[-1]!=st: path.append(prev[path[-1]])
    return np.array([(gs[j],gs[i]) for i,j in path[::-1]])
def smoothpath(p,sig=1.7):
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]
    t=np.arange(0,d[-1],.2); q=np.stack([np.interp(t,d,p[:,0]),np.interp(t,d,p[:,1])],1)
    k=int(sig/.2); w=np.exp(-.5*(np.arange(-3*k,3*k+1)/k)**2); w/=w.sum()
    pad=np.pad(q,((3*k,3*k),(0,0)),'reflect',reflect_type='odd')
    return np.stack([np.convolve(pad[:,c],w,'valid') for c in (0,1)],1)
def edgept(side,f):
    v=-H+f*2*H
    return {'W':(-H,v),'E':(H,v),'S':(v,-H),'N':(v,H)}[side]
opp={'W':'E','E':'W','S':'N','N':'S'}
others=[x for x in 'WESN' if x!=coast]
a_,b_=[x for x in others if x!=opp[coast]]; far_=opp[coast]
plan=[('road',edgept(a_,R.uniform(.2,.45)),edgept(b_,R.uniform(.55,.8))),
      ('road',edgept(far_,R.uniform(.25,.75)),edgept(a_ if R.random()<.5 else b_,R.uniform(.12,.3))),
      ('rail',edgept(a_,R.uniform(.6,.82)),edgept(b_,R.uniform(.15,.4))),
      ('rail',edgept(far_,R.uniform(.12,.88)),edgept(b_ if R.random()<.5 else a_,R.uniform(.35,.65)))]
def mark(path,r,val):
    for x,y in path[::4]:
        cost[(np.abs(GX-x)<r)&(np.abs(GY-y)<r)]+=val
nets=[]
for kind,a,b in plan:
    goal=np.zeros(GX.shape,bool)
    goal[(np.hypot(GX-b[0],GY-b[1])<1.0)]=True
    p=route(a,goal); nets.append((kind,smoothpath(p),1.0)); mark(p,1.6,1.6)
# every city gets its own exit to a highway
for pl in plots:
    roadpts=np.concatenate([p for k,p,w in nets if k=='road'])
    poly=np.array(pl['poly']); mids=(poly+np.roll(poly,-1,0))/2
    dm=np.array([np.hypot(*(roadpts-m).T).min() for m in mids]); m=mids[dm.argmin()]
    c=np.array(pl['c']); start=m+(m-c)/np.linalg.norm(m-c)*2.0
    if dm.min()<2.5: nets.append(('spur',np.linspace(m,roadpts[np.hypot(*(roadpts-m).T).argmin()],20),.7)); continue
    goal=np.zeros(GX.shape,bool)
    for x,y in roadpts[::3]: goal[int(round((y+H)/(2*H)*(G-1))),int(round((x+H)/(2*H)*(G-1)))]=True
    p=route(start,goal); nets.append(('spur',smoothpath(np.vstack([m,p]),1.0),.7))
allcor=np.concatenate([p for k,p,w in nets])

# ---- texture
tx=np.linspace(-H,H,TEX).astype(np.float32)
TX,TY=np.meshgrid(tx,tx)
def up(a): return np.asarray(Image.fromarray(a.astype(np.float32),mode='F').resize((TEX,TEX),Image.BILINEAR))
TZ=up(Z)
gy,gx=np.gradient(Z,2*H/(N-1)); slope=up(np.hypot(gx,gy))
def col(c): return np.array(c,np.float32)
def mix(img,c,m): return img+(col(c)-img)*m[...,None].astype(np.float32)
def tn(s,off,o=4): return fbm(TX,TY,s,off,o).astype(np.float32)
img=np.ones((TEX,TEX,3),np.float32)*col((92,124,54))
img=mix(img,(122,140,66),smooth(.42,.68,tn(9,200)))
img=mix(img,(70,106,48),smooth(.45,.7,tn(5,210)))
img=mix(img,(148,138,88),smooth(.62,.8,tn(3,220))*.7)
# farm fields on flat land away from plots
pm=np.zeros((N,N),np.float32)
for p in plots: pm=np.maximum(pm,(sdf(X,Y,p['poly'])<.6).astype(np.float32))
pm=up(pm) if False else np.asarray(Image.fromarray(pm,mode='F').resize((TEX,TEX),Image.BILINEAR))
ang=R.uniform(-.5,.5); wx=TX+(tn(14,230,3)-.5)*5; wy=TY+(tn(14,231,3)-.5)*5
u=wx*math.cos(ang)+wy*math.sin(ang); v=-wx*math.sin(ang)+wy*math.cos(ang)
cu=np.floor(u/2.6).astype(int); cv=np.floor(v/1.7).astype(int)
cells=np.random.default_rng(seed+5).random((256,256))[cu%256,cv%256]
farm=smooth(.5,.56,tn(17,240,3))*(slope<.3)*(TZ>.18)*(TZ<1.6)*(1-pm)
pal=[(178,160,84),(132,152,62),(160,120,80),(196,178,104),(98,138,58),(146,160,90)]
for k,c in enumerate(pal):
    m=farm*((cells*len(pal)).astype(int)==k)
    stripe=0.9+0.1*np.sin(v*38)
    img=np.where((m>.5)[...,None],col(c)*stripe[...,None],img)
edge=((np.abs(u/2.6-np.round(u/2.6))<.03)|(np.abs(v/1.7-np.round(v/1.7))<.045))*farm
img=mix(img,(74,98,44),edge*.9)
forest=smooth(.52,.6,tn(12,250))*(1-pm*.8)*(1-farm)
img=mix(img,(46,80,40),forest*.85)
img=mix(img,(122,108,80),smooth(.55,1.1,slope)*.8)
rock=np.maximum(smooth(2.6,4.6,TZ+(tn(2.5,260)-.5)*2.5),smooth(1.0,1.7,slope))
img=mix(img,(128,120,110),rock)
img=mix(img,(92,88,84),rock*smooth(.45,.7,tn(.9,270)))
img=mix(img,(238,240,244),smooth(8.2,9.6,TZ+(tn(1.5,280)-.5)*3)*smooth(2.4,.9,slope))
img=mix(img,(214,194,146),smooth(.17,.04,TZ))
img*=(0.86+0.28*tn(.35,290,3))[...,None]
img*=(0.93+0.14*np.random.default_rng(seed).random((TEX,TEX),np.float32))[...,None]
# water colours
depth=np.clip(-up(height(X,Y))/1.1,0,1)
cdT=up(coastdist(X,Y))
water=np.ones_like(img)*col((64,150,168))
water=mix(water,(26,92,136),smooth(.04,.35,depth))
water=mix(water,(16,58,104),smooth(.35,1,depth))
water=mix(water,(196,224,224),smooth(1.4,.1,np.abs(cdT+.25))*smooth(.45,.7,tn(.7,300))*.8)
water*=(0.94+0.12*tn(2,310))[...,None]

def bimg(name,arr):
    a=np.clip(arr[::1],0,255).astype(np.uint8)
    p=f'{out}.{name}.png'; Image.fromarray(a[::-1]).save(p)
    return bpy.data.images.load(p)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
def mat(name,color=None,image=None,rough=.9,bump=0.0,bscale=1.0,metal=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree
    b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if color is not None:
        c=[(v/255)**2.2 for v in color]; b.inputs['Base Color'].default_value=(*c,1)
    if image:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=image; nt.links.new(t.outputs['Color'],b.inputs['Base Color'])
    if bump:
        nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=bscale
        g=nt.nodes.new('ShaderNodeNewGeometry'); nt.links.new(g.outputs['Position'],nz.inputs['Vector'])
        bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.25
        nt.links.new(nz.outputs['Fac'],bp.inputs['Height']); nt.links.new(bp.outputs['Normal'],b.inputs['Normal'])
    return m
XF=None
def xf(x,y):
    cx,cy,a=XF; return (cx+x*math.cos(a)-y*math.sin(a), cy+x*math.sin(a)+y*math.cos(a))
def obj(name,verts,faces,m,uvs=None):
    if XF: verts=[(*xf(v[0],v[1]),v[2]) for v in verts]
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    if uvs is not None:
        l=me.uv_layers.new()
        l.data.foreach_set('uv',np.array(uvs,np.float32).ravel())
    me.materials.append(m)
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); return o

def grid(name,xs_,Zg,m):
    n=len(xs_); Xg,Yg=np.meshgrid(xs_,xs_)
    V=np.stack([Xg,Yg,Zg],2).reshape(-1,3)
    idx=np.arange(n*n).reshape(n,n)
    F=np.stack([idx[:-1,:-1],idx[:-1,1:],idx[1:,1:],idx[1:,:-1]],2).reshape(-1,4)
    uv=((V[F.ravel()][:,:2]+H)/(2*H))
    o=obj(name,V.tolist(),F.tolist(),m,uv)
    o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons))
grid('land',xs,Z,mat('land',image=bimg('land',img),rough=.95,bump=.45,bscale=2.2))
grid('water',np.linspace(-H,H,200),np.zeros((200,200)),mat('water',image=bimg('water',water),rough=.16,bump=.12,bscale=1.6))
# cut-away sides of the region slab
soil=mat('soil',(112,86,62),bump=.4,bscale=1.2); sea=mat('seaside',(18,62,104),rough=.3)
for side in range(4):
    V=[];F=[];WV=[];WF=[]
    for a in range(N):
        if side==0: x,y,z=xs[a],-H,Z[0,a]
        elif side==1: x,y,z=H,xs[a],Z[a,-1]
        elif side==2: x,y,z=xs[a],H,Z[-1,a]
        else: x,y,z=-H,xs[a],Z[a,0]
        V+= [(x,y,z),(x,y,-3)]
        WV+=[(x*1.0005,y*1.0005,max(z,0)),(x*1.0005,y*1.0005,min(z,0))]
        if a: n=len(V); F.append((n-4,n-3,n-1,n-2)); 
        if a and min(Z.min(),0)<0: n=len(WV); WF.append((n-4,n-3,n-1,n-2))
    obj('side',V,F,soil); obj('wside',WV,WF,sea)

# ---- trees (instanced)
def proto(kind,m):
    bm=bmesh.new()
    if kind=='con':
        bmesh.ops.create_cone(bm,cap_ends=True,segments=7,radius1=.22,radius2=0,depth=.7)
        bmesh.ops.translate(bm,verts=bm.verts,vec=(0,0,.38))
    else:
        bmesh.ops.create_icosphere(bm,subdivisions=2,radius=.25)
        for v in bm.verts: v.co*=R.uniform(.8,1.2)
        bmesh.ops.translate(bm,verts=bm.verts,vec=(0,0,.3))
    me=bpy.data.meshes.new(kind); bm.to_mesh(me); bm.free(); me.materials.append(m); return me
protos=[proto('con',mat('t1',(44,82,42),bump=.8,bscale=9)),proto('con',mat('t2',(62,98,48),bump=.8,bscale=9)),
        proto('bro',mat('t3',(72,112,40),bump=1,bscale=8)),proto('bro',mat('t4',(106,132,46),bump=1,bscale=8))]
pass
def tree(x,y,s,k):
    if XF: x,y=xf(x,y)
    o=bpy.data.objects.new('t',protos[k]); o.location=(x,y,float(Hat(np.float64(x),np.float64(y)))-.03)
    o.scale=(s,s,s*R.uniform(.85,1.3)); o.rotation_euler.z=R.random()*6.28; sc.collection.objects.link(o)
M=90000
px=rng.uniform(-H,H,M); py=rng.uniform(-H,H,M)
dens=smooth(.51,.6,fbm(px,py,12,250,4)); zz=Hat(px,py)

keep=(rng.random(M)<dens*.8+.012)&(zz>.14)&(zz<5.5)&(coastdist(px,py)>.5)&(river_dist(px,py)>.3)
for i in range(0,len(allcor),5):
    keep&=(np.abs(px-allcor[i,0])>.85)|(np.abs(py-allcor[i,1])>.85)
order=[0,2,4,1,3,6]
built=[i for i in (0,3,5) if i<len(plots)]
for i,p in enumerate(plots):
    inside=sdf(px,py,p['poly'])<.3
    if i in built: keep&=~inside
    else: keep&=~(inside&(rng.random(M)<.55))
for i in np.nonzero(keep)[0][:30000]:
    k=R.choice([0,1]) if zz[i]>1.3 else R.choice([0,2,2,3])
    tree(float(px[i]),float(py[i]),R.uniform(.55,1.05),k)

# ---- ribbons
def ribbon(name,path,width,lift,m,zfix=None,off=0.0):
    V=[];F=[]
    z=np.maximum(Hat(path[:,0],path[:,1]),0.0) if zfix is None else zfix
    for a in range(len(path)):
        d=path[min(a+1,len(path)-1)]-path[max(a-1,0)]; d=d/(np.linalg.norm(d)+1e-9); n=np.array([-d[1],d[0]])
        c=path[a]+n*off
        V+=[(c[0]+n[0]*width/2,c[1]+n[1]*width/2,z[a]+lift),(c[0]-n[0]*width/2,c[1]-n[1]*width/2,z[a]+lift)]
        if a: q=len(V); F.append((q-4,q-3,q-1,q-2))
    if F: obj(name,V,F,m)
def deck(path):
    z=np.maximum(Hat(path[:,0],path[:,1]),0.0)
    wet=river_dist(path[:,0],path[:,1])<1.2
    z=np.where(wet,np.maximum(z,.75),z)
    for _ in range(14):
        zz_=np.convolve(np.pad(z,4,'edge'),np.ones(9)/9,'valid'); z=np.maximum(z,zz_)
    return z
asphalt=mat('asphalt',(52,54,60),rough=.8); white=mat('white',(236,236,230)); yellow=mat('yellow',(236,190,70))
ballast=mat('ballast',(150,136,120),bump=1,bscale=14); steel=mat('steel',(70,66,66),rough=.35,metal=.8)
tie=mat('tie',(96,72,54)); shoulder=mat('shoulder',(166,160,146)); pier=mat('pier',(188,184,176))
def box(cx,cy,z0,z1,w,d,rot,m):
    c,s=math.cos(rot),math.sin(rot)
    V=[(cx+c*a-s*b,cy+s*a+c*b,z) for z in (z0,z1) for a,b in ((-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2))]
    obj('b',V,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
girder=mat('girder',(214,92,58),rough=.45,metal=.3); rail_edge=mat('para',(224,222,214))
def seg(a,b,t,m):
    a=Vector(a); b=Vector(b); d=b-a
    if d.length<1e-4: return
    u=d.cross(Vector((0,0,1)))
    u=(u.normalized() if u.length>1e-6 else Vector((1,0,0)))*t/2; v=d.cross(u).normalized()*t/2
    V=[tuple(p+q) for p in (a,b) for q in (-u-v,u-v,u+v,-u+v)]
    obj('s',V,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
railpts=np.concatenate([p for k,p,w in nets if k=='rail'])
def runs_of(mask):
    out=[];s_=None
    for a,o in enumerate(mask):
        if o and s_ is None: s_=a
        if (not o or a==len(mask)-1) and s_ is not None: out.append((s_,a)); s_=None
    return out
def decks(line,isroad):
    g=Hat(line[:,0],line[:,1])
    wet=(height(line[:,0],line[:,1])<0.02)|(river_dist(line[:,0],line[:,1])<.15)
    wet&=(np.abs(line[:,0])<H-.5)&(np.abs(line[:,1])<H-.5)
    z=np.clip(g,0,2.2)
    for a,b in runs_of(wet): z[max(a-2,0):b+2]=1.05
    if isroad:   # flyover where the highway crosses a railway
        near=np.array([np.hypot(*(railpts-q).T).min()<.5 for q in line])
        for a,b in runs_of(near):
            if b-a<22: z[max(a-2,0):b+2]=np.maximum(z[max(a-2,0):b+2],g[a]+.75)
    base=z.copy()
    for _ in range(4): z=np.maximum(base,np.convolve(np.pad(z,8,'edge'),np.ones(17)/17,'valid'))
    return z,wet
for kind,line,wsc in nets:
    isroad=kind!='rail'
    z,wet=decks(line,isroad)
    if isroad:
        ribbon('sh',line,1.15*wsc,.08,shoulder,z); ribbon('rd',line,.94*wsc,.11,asphalt,z)
        if kind=='road':
            for off in (-.35,.35): ribbon('ln',line,.05,.125,white,z,off)
        ribbon('md',line,.09*wsc,.13,yellow,z)
    else:
        ribbon('bl',line,.74,.08,ballast,z)
        for a in range(0,len(line)-1,2):
            d=line[a+1]-line[a]
            box(line[a,0],line[a,1],z[a]+.09,z[a]+.115,.07,.5,math.atan2(d[1],d[0]),tie)
        for off in (-.15,.15): ribbon('rl',line,.055,.135,steel,z,off)
    for a in range(0,len(line),6):
        gg=float(Hat(line[a,0],line[a,1]))
        if z[a]-max(gg,0)>.18 or gg<0:
            d=line[min(a+1,len(line)-1)]-line[max(a-1,0)]
            box(line[a,0],line[a,1],-.4,z[a]+.07,.25,1.0*wsc,math.atan2(d[1],d[0]),pier)
    # bridges: parapets and painted steel arches over every water crossing
    for a,b in runs_of(wet):
        a=max(a-4,0); b=min(b+4,len(line)-1)
        if b-a<6: continue
        span=(b-a)*.2
        for off in (-.62*wsc,.62*wsc):
            pts=[]
            for i in range(a,b+1):
                d=line[min(i+1,len(line)-1)]-line[max(i-1,0)]; d=d/(np.linalg.norm(d)+1e-9)
                q=line[i]+np.array([-d[1],d[0]])*off
                pts.append((q[0],q[1],z[i]))
            top=[(x,y,zz_+.16+min(2.0,.42*span)*math.sin(math.pi*k/(len(pts)-1))) for k,(x,y,zz_) in enumerate(pts)]
            for k in range(len(pts)-1):
                seg((pts[k][0],pts[k][1],pts[k][2]+.2),(pts[k+1][0],pts[k+1][1],pts[k+1][2]+.2),.09,rail_edge)
                seg(top[k],top[k+1],.17*wsc,girder)
            for k in range(3,len(pts)-2,4): seg((pts[k][0],pts[k][1],pts[k][2]+.15),top[k],.07,girder)

# ---- cities
def facade(kind,base,glass):
    W=64; a=np.ones((W,W,3))*np.array(base,float)
    for j in range(4):
        for i in range(4):
            x0,y0=i*16+4,j*16+3
            a[y0:y0+10,x0:x0+8]=np.array(glass)*R.uniform(.75,1.2)
    a*=(0.93+0.14*np.random.default_rng(3).random((W,W)))[...,None]
    return mat(kind,image=bimg(kind,a),rough=.25 if kind.startswith('glass') else .8)
walls=[facade('brick',(166,92,70),(60,70,90)),facade('cream',(218,202,170),(70,84,104)),facade('conc',(176,176,178),(66,80,100)),
       facade('white',(230,230,228),(90,120,150))]
glass=[facade('glassA',(150,176,196),(56,108,150)),facade('glassB',(120,140,150),(44,90,110))]
roofs=[mat('r0',(128,126,124),bump=.5,bscale=10),mat('r1',(164,78,58),bump=.6,bscale=12),mat('r2',(90,92,100),bump=.6,bscale=12),mat('r3',(196,192,184))]
def tower(cx,cy,z,w,d,h,wm,rm):
    V=[(cx+a*w/2,cy+b*d/2,z+c*h) for c in (0,1) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
    F=[(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    uv=[]
    for ln in (w,d,w,d): uv+=[(0,0),(ln/.8,0),(ln/.8,h/.8),(0,h/.8)]
    obj('tw',V,F,wm,uv); obj('rf',V,[(4,5,6,7)],rm)
def house(cx,cy,z,w,d,h,wm,rm):
    tower(cx,cy,z,w,d,h,wm,rm)
    z1=z+h; V=[(cx-w/2,cy-d/2,z1),(cx+w/2,cy-d/2,z1),(cx+w/2,cy+d/2,z1),(cx-w/2,cy+d/2,z1),(cx-w/2,cy,z1+d*.4),(cx+w/2,cy,z1+d*.4)]
    obj('pr',V,[(0,1,5,4),(2,3,4,5),(0,4,3),(1,2,5)],rm)
pave=mat('pave',(158,154,146),bump=.3,bscale=8); lawn=mat('lawn',(96,140,60),bump=.5,bscale=6)
names=R.sample(['Alder Vale','Northgate','Zephyr Cove','Fairhaven','Brightwater','Cedar Point','Stonebridge','Kestrel Bay'],3)
for rank,i in enumerate(built):
    pl=plots[i]; cx,cy=pl['c']; ang=R.uniform(0,math.pi/2)
    XF=(cx,cy,ang); step=1.9
    fill=[.82,.66,.5][rank]; reach=pl['size']*1.1
    def ok(x,y):
        wx,wy=xf(x,y)
        return float(sdf(np.float64(wx),np.float64(wy),pl['poly']))<-.7 and math.hypot(x,y)<pl['size']*fill and float(Hat(np.float64(wx),np.float64(wy)))>.12 and float(river_dist(np.array([wx]),np.array([wy]))[0])>.8
    nn=int(reach/step)+1
    cells=[(a*step,b*step) for a in range(-nn,nn) for b in range(-nn,nn) if ok(a*step+step/2,b*step+step/2)]
    for x0,y0 in cells:
        bx,by=x0+step/2,y0+step/2; wx,wy=xf(bx,by); z=float(Hat(np.float64(wx),np.float64(wy)))
        r=math.hypot(bx,by)/(pl['size']*fill)
        for sx,sy,w_,d_ in ((x0,by,.32,step),(x0+step,by,.32,step),(bx,y0,step,.32),(bx,y0+step,step,.32)):
            box(sx,sy,z,z+.07,w_,d_,0,asphalt)
        if R.random()<.07:
            box(bx,by,z-.1,z+.06,step-.4,step-.4,0,lawn)
            XF_=XF
            for _ in range(10): tree(bx+R.uniform(-.6,.6),by+R.uniform(-.6,.6),R.uniform(.5,.8),R.choice([2,3]))
            continue
        box(bx,by,z-.1,z+.05,step-.36,step-.36,0,pave if r<.6 else lawn)
        if r<.34 and rank<2:
            h=R.uniform(2.2,5.6 if rank==0 else 3.4)*(1.1-r)
            tower(bx,by,z,R.uniform(.8,1.15),R.uniform(.8,1.15),h,R.choice(glass+[walls[3]]),roofs[0])
            tower(bx,by,z+h,.4,.4,R.uniform(.1,.7),walls[2],roofs[3])
        elif r<.68:
            for dx in (-.36,.36):
                for dy in (-.36,.36): tower(bx+dx,by+dy,z,.56,.56,R.uniform(.45,1.3),R.choice(walls),R.choice([roofs[0],roofs[2],roofs[3]]))
        else:
            for dx in (-.47,0,.47):
                for dy in (-.4,.4):
                    if R.random()<.82: house(bx+dx,by+dy,z,.34,.32,R.uniform(.2,.3),R.choice(walls[:2]+[walls[3]]),R.choice([roofs[1],roofs[1],roofs[2]]))
    XF=None
# plot borders, thin and see-through
bm_=mat('border',(255,255,255))
b=bm_.node_tree.nodes['Principled BSDF']; b.inputs['Alpha'].default_value=.55; b.inputs['Emission Color'].default_value=(1,1,1,1); b.inputs['Emission Strength'].default_value=.35
for pl in plots:
    c=pl['poly']+[pl['poly'][0]]
    for a in range(len(pl['poly'])):
        p=np.linspace(c[a],c[a+1],120); ribbon('pb',p,.18,.2,bm_)

# ---- light, camera
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True
bg=w.node_tree.nodes['Background']; bg.inputs['Color'].default_value=(.36,.55,.82,1); bg.inputs['Strength'].default_value=.75
sun=bpy.data.lights.new('s','SUN'); sun.energy=4.2; sun.color=(1,.91,.78); sun.angle=.03
so=bpy.data.objects.new('s',sun); sc.collection.objects.link(so); so.rotation_euler=(math.radians(48),0,math.radians(-48))
cam=bpy.data.cameras.new('c'); cam.lens=52
co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
tgt=Vector((-10,-3,0)); pitch=math.radians(48); dist=200
co.location=tgt+Vector((0,-math.cos(pitch),math.sin(pitch)))*dist
co.rotation_euler=(math.radians(90)-pitch,0,0)
sc.render.engine='CYCLES'; sc.cycles.samples=spp; sc.cycles.use_denoising=True; sc.cycles.max_bounces=4
sc.render.resolution_x=res; sc.render.resolution_y=res*9//16
sc.view_settings.view_transform='Standard'; sc.view_settings.look='None'; sc.view_settings.exposure=-0.05
sc.render.filepath=out+'.raw.png'
bpy.context.view_layer.update()
bpy.ops.render.render(write_still=True)
im=Image.open(out+'.raw.png').convert('RGB'); d=ImageDraw.Draw(im); W_,H_=im.size
k=W_/1600
def F(n): return ImageFont.truetype(FONT,int(n*k))
ov=Image.new('RGBA',im.size,(0,0,0,0)); o=ImageDraw.Draw(ov)
def rr(x,y,w,h,fill,r=10,outline=None): o.rounded_rectangle([x*k,y*k,(x+w)*k,(y+h)*k],r*k,fill=fill,outline=outline)
def tx_(x,y,t,n,fill=(255,255,255,255),anchor='mm'): o.text((x*k,y*k),t,font=F(n),fill=fill,anchor=anchor)
def screen(c,z): p=world_to_camera_view(sc,co,Vector((c[0],c[1],z))); return p.x*1600,(1-p.y)*900
for rank,i in enumerate(built):
    x,y=screen((plots[i]['c'][0],plots[i]['c'][1]-plots[i]['size']*.55),1.0)
    t=names[rank]+['  ·  48,200','  ·  17,500','  ·  4,300'][rank]
    tw=F(19).getlength(t)/k
    rr(x-tw/2-10,y-15,tw+20,30,(24,30,34,235),8); tx_(x,y,t,19)
panel=(28,33,36,232); gold=(232,182,104,255); btn=(62,68,72,255)
rr(22,200,268,500,panel,14)
tx_(156,238,'SYNCITY',36); tx_(156,272,'U N L I M I T E D',15,(190,194,196,255)); tx_(156,298,'REGION  ·  NEW MAP',13,(160,166,170,255))
tx_(40,334,'SAMPLE CITIES',13,(170,176,180,255),'lm')
for n_,y in zip(names,(350,394,438)): rr(36,y,240,38,btn,8); tx_(156,y+19,n_,16)
for t,y,c,tc in (('New City',498,gold,(30,26,20,255)),('Load City',542,btn,(255,255,255,255)),('New random map',586,btn,(255,255,255,255)),('Settings',630,btn,(255,255,255,255))):
    rr(36,y,240,38,c,8); tx_(156,y+19,t,16,tc)
tx_(156,684,'Quit',15,(200,204,206,255))
free=[i for i in range(len(plots)) if i not in built]
big=free[0]; small=free[-1]
x,y=screen(plots[big]['c'],.8)
rr(x-92,y-28,184,52,(24,30,34,235),8,gold); tx_(x,y-12,'Large land',18,gold); tx_(x,y+10,'lots of room to grow',14)
x,y=screen(plots[small]['c'],.8)
rr(x-72,y-28,144,52,(24,30,34,235),8); tx_(x,y-12,'Small land',18); tx_(x,y+10,'compact town',14)
im=Image.alpha_composite(im.convert('RGBA'),ov).convert('RGB'); d=ImageDraw.Draw(im); fs=F(30)
t=sys.argv[6]
d.rounded_rectangle([18,18,44+d.textlength(t,font=fs),34+W_//52+12],10,fill=(24,30,34)); d.text((31,28),t,font=fs,fill=(255,255,255))
im.save(out+'.jpg',quality=92)
