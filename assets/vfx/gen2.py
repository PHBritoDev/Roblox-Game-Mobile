import numpy as np
from PIL import Image, ImageFilter
exec(open('gen.py').read().split('# 1 crescent')[0])
def fbm(n,oct=5,seed=0):
    r=np.random.default_rng(seed); acc=np.zeros((n,n)); amp=1;tot=0
    for o in range(oct):
        s=2**(o+2); g=r.random((s,s))
        acc+=amp*np.array(Image.fromarray((g*255).astype(np.uint8)).resize((n,n),Image.BICUBIC))/255; tot+=amp; amp*=0.5
    return acc/tot
# crescent: square 1024, arc spans ~220deg around center, opening toward bottom-left
N=1024
x,y=grid(N); r=np.sqrt(x*x+y*y); ang=np.arctan2(-y,x)  # 0=right, ccw
# param along arc: from a0 to a1
a0=np.radians(-40); a1=np.radians(200)
t=((ang-a0)%(2*np.pi))/(a1-a0)
valid=(t>=0)&(t<=1)
tt=np.clip(t,0,1)
R=0.86
# thickness grows toward head (t=1) then tip tapers sharply
th=0.40*np.sin(np.pi*np.clip(tt,0,1))**0.55*(0.25+0.75*tt)
d=R-r  # inside distance from outer edge
inner=np.clip(d/np.maximum(th,1e-3),0,1)
body=np.where((d>=0)&(d<=th), (1-inner)**0.85, 0)
outer_aa=np.exp(-(np.minimum(d,0)/0.006)**2)*(d<0)
edge=np.exp(-(d/0.012)**2)
# radial streaks
rng2=np.random.default_rng(17)
nz=rng2.random(256); nz=np.array(Image.fromarray((nz*255).astype(np.uint8)[None,:]).resize((2048,1),Image.BICUBIC))[0]/255.0
rq=(np.clip((r-0.4)/0.6,0,0.999)*2047).astype(int)
streak=0.45+0.55*nz[rq]
headfade=(1-np.clip((tt-0.92)/0.08,0,1))
tailfade=np.clip(tt/0.45,0,1)**1.2
a=(body*streak*1.15+edge*0.95+outer_aa*0.2)*valid*headfade*tailfade
a=np.array(Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)))/255.0
save(a,'slash_crescent')
# flame tongue 256x512
W,H=256,512
x,y=grid(W,H)
f=fbm(512,5,8)[:, :256]
yy=(y+1)/2   # 0 top .. 1 bottom
w=0.62*np.sqrt(np.clip(yy,0,1))*(1-0.4*yy**3)+0.01
xs=x+0.25*(f-0.5)*(1-yy)
shape=np.exp(-(xs/w)**2*1.8)*np.clip((1-yy)*6,0,1)**0.4*np.clip(yy*1.6,0,1)
a=np.clip(shape*(0.5+0.9*f)-0.12,0,1)**0.9
save(a,'aura_flame')
