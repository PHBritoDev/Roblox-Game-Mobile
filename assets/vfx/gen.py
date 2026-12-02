import numpy as np
from PIL import Image, ImageFilter
rng=np.random.default_rng(7)
def save(a,name):
    a=np.clip(a,0,1)
    rgba=np.zeros(a.shape[:2]+(4,),np.uint8)
    if a.ndim==2:
        rgba[...,0:3]=255; rgba[...,3]=(a*255).astype(np.uint8)
    else:
        rgba[...,0:3]=(a[...,0:3]*255).astype(np.uint8); rgba[...,3]=(a[...,3]*255).astype(np.uint8)
    Image.fromarray(rgba,'RGBA').save(name+'.png')
def grid(n,m=None):
    m=m or n
    y,x=np.mgrid[0:m,0:n]
    return (x+0.5)/n*2-1,(y+0.5)/m*2-1
def smooth(e0,e1,x):
    t=np.clip((x-e0)/(e1-e0),0,1); return t*t*(3-2*t)
def streaks(n_ang,shape,freq,seed):
    r=np.random.default_rng(seed)
    v=r.random(freq); v=np.repeat(v,int(np.ceil(shape/freq)))[:shape]
    return np.array(Image.fromarray((v*255).astype(np.uint8)[None,:]).resize((shape,1),Image.BICUBIC))[0]/255.0

# 1 crescent slash (white-hot core w/ streaks), 1024x512, arc center at bottom-middle
W,H=1024,512
x,y=grid(W,H); X=x*1.0; Y=(y+1.0)*1.0  # y from 0(top)..2(bottom)
cy=1.95
r=np.sqrt(X**2+((Y-cy)*1.0)**2)
ang=np.arctan2(X,(cy-Y))  # -pi..pi, 0 = up
R0=1.62
t=(ang+1.25)/2.5  # 0..1 along arc
along=np.clip(t,0,1)
inside=(t>0)&(t<1)
thick=0.30*np.sin(np.clip(along,0,1)*np.pi)**0.7*(0.35+0.65*along)
d=(R0-r)  # positive inside radius
band=np.where(d>0, np.exp(-(d/np.maximum(thick,1e-3))**2*1.4), np.exp(-(d/0.012)**2))
edge=np.exp(-(np.abs(d)/0.022)**2)  # sharp outer edge highlight

angq=((ang+np.pi)/(2*np.pi)*2048).astype(int)%2048
rad_noise=np.random.default_rng(3).random(512)
rq=(np.clip(r/2.2,0,0.999)*512).astype(int)
noise=np.array(Image.fromarray((rad_noise*255).astype(np.uint8)[None,:]).resize((512,1),Image.BICUBIC))[0]/255.0
streak=0.55+0.45*noise[rq]
fade_tail=smooth(0.0,0.35,along)*(1-smooth(0.9,1.0,along))
a=(band*streak*0.85+edge*1.0)*fade_tail*inside
save(a,'slash_crescent')

# 2 trail strip 512x128: x=0 newest(left) -> 1 oldest; y across blade
W,H=512,128
x,y=grid(W,H); u=(x+1)/2; v=np.abs(y)
core=np.exp(-(v/0.18)**2)
tipEdge=np.exp(-((y+0.85)/0.08)**2)
lines=np.array([0.5+0.5*np.sin(yy*60+np.random.default_rng(5).random()*6) for yy in y[:,0]])[:,None]
nz=np.random.default_rng(9).random((H,1)); nz=np.array(Image.fromarray((nz*255).astype(np.uint8)).resize((1,H),Image.BICUBIC))/255.0
a=(0.35*core+0.65*(0.4+0.6*nz)*(1-v**2)+tipEdge*0.8)*(1-u)**1.4
save(a,'trail_strip')

# 3 soft glow 256
x,y=grid(256); r=np.sqrt(x*x+y*y)
save(np.exp(-(r/0.42)**2)*(1-smooth(0.9,1,r)),'glow_soft')

# 4 star flare 512
x,y=grid(512); r=np.sqrt(x*x+y*y)
star=np.exp(-(np.abs(x)/0.018))*np.exp(-np.abs(y)/0.65)+np.exp(-(np.abs(y)/0.018))*np.exp(-np.abs(x)/0.65)
dx=(x+y)/np.sqrt(2); dy=(x-y)/np.sqrt(2)
star2=0.45*(np.exp(-(np.abs(dx)/0.012))*np.exp(-np.abs(dy)/0.35)+np.exp(-(np.abs(dy)/0.012))*np.exp(-np.abs(dx)/0.35))
core=np.exp(-(r/0.09)**2)+0.5*np.exp(-(r/0.3)**2)
save((star+star2+core)*(1-smooth(0.92,1,r)),'flare_star')

# 5 spark streak 256x64
x,y=grid(256,64)
a=np.exp(-(y/0.25)**2)*np.clip(1-np.abs(x),0,1)**0.6*np.where(x>0,1-x*0.2,1+x*0.0)
a*=(0.6+0.4*np.exp(-((x-0.6)/0.2)**2))
save(a,'spark_streak')

# 6 shockwave ring 512
x,y=grid(512); r=np.sqrt(x*x+y*y)
ring=np.exp(-((r-0.86)/0.035)**2)+0.45*np.exp(-((r-0.80)/0.09)**2)*(r<0.86)
aa=np.arctan2(y,x); n=np.random.default_rng(11).random(64)
nn=np.array(Image.fromarray((n*255).astype(np.uint8)[None,:]).resize((720,1),Image.BICUBIC))[0]/255
ring*= 0.65+0.35*nn[((aa+np.pi)/(2*np.pi)*719).astype(int)]
save(ring,'shock_ring')

# 7 anime hit burst lines 512
x,y=grid(512); r=np.sqrt(x*x+y*y); aa=np.arctan2(y,x)
rr=np.random.default_rng(21)
acc=np.zeros_like(r)
for i in range(34):
    a0=rr.uniform(-np.pi,np.pi); w=rr.uniform(0.012,0.05); L=rr.uniform(0.55,1.0); s=rr.uniform(0.05,0.3)
    da=np.angle(np.exp(1j*(aa-a0)))
    taper=np.clip((r-s)/(L-s),0,1)
    width=w*(1-taper)**0.8
    acc=np.maximum(acc,np.exp(-(da/np.maximum(width,1e-4))**2)*(r>s)*(r<L)*(1-taper**3))
acc=np.maximum(acc,np.exp(-(r/0.16)**2))
save(acc,'hit_burst')

# 8 ground crack + embers (RGBA colored)
x,y=grid(512); r=np.sqrt(x*x+y*y); aa=np.arctan2(y,x)
img=Image.new('L',(512,512),0)
from PIL import ImageDraw
dr=ImageDraw.Draw(img)
rr=np.random.default_rng(4)
def crack(x0,y0,ang,length,w,depth):
    pts=[(x0,y0)]
    cx,cy=x0,y0
    for i in range(int(length/10)):
        ang+=rr.normal(0,0.35); cx+=np.cos(ang)*10; cy+=np.sin(ang)*10; pts.append((cx,cy))
        if depth>0 and rr.random()<0.12: crack(cx,cy,ang+rr.choice([-1,1])*rr.uniform(0.5,1.1),length*0.45,max(1,w-2),depth-1)
    dr.line(pts,fill=255,width=w)
for i in range(11):
    crack(256,256,i/11*2*np.pi+rr.normal(0,0.2),rr.uniform(150,230),5,2)
c=np.array(img.filter(ImageFilter.GaussianBlur(1.2)))/255.0
glow=np.array(img.filter(ImageFilter.GaussianBlur(7)))/255.0
falloff=1-smooth(0.55,1.0,r)
center=np.exp(-(r/0.35)**2)
a=np.clip(c*1.0+glow*0.8+center*0.55,0,1)*falloff
rgb=np.stack([np.ones_like(a), 0.55+0.45*c, 0.35+0.65*c*c],-1)
save(np.concatenate([rgb,a[...,None]],-1),'ground_crack')

# 9 petal sprite 128
x,y=grid(128); 
px=x*1.0; py=y*1.25
body=((px/0.55)**2+((py+0.1)/0.95)**2)<1
notch=((px/0.13)**2+((py+0.95)/0.28)**2)<1
m=(body&~notch).astype(float)
m=np.array(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)))/255
shade=0.75+0.25*(1-(py+1)/2)
vein=1-0.25*np.exp(-(px/0.03)**2)*(py>-0.6)
rgb=np.stack([np.ones_like(m),0.80*shade*vein+0.1,0.88*shade*vein+0.08],-1)
save(np.concatenate([np.clip(rgb,0,1),m[...,None]],-1),'petal')

# 10 smoke/wisp 256
def fbm(n,oct=5,seed=0):
    r=np.random.default_rng(seed); acc=np.zeros((n,n)); amp=1;tot=0
    for o in range(oct):
        s=2**(o+2); g=r.random((s,s))
        acc+=amp*np.array(Image.fromarray((g*255).astype(np.uint8)).resize((n,n),Image.BICUBIC))/255; tot+=amp; amp*=0.5
    return acc/tot
x,y=grid(256); r=np.sqrt(x*x+y*y)
f=fbm(256,5,2)
save(np.clip((f-0.35)*2.2,0,1)*np.exp(-(r/0.6)**2),'smoke_wisp')

# 11 aura flame tongue 128x256
x,y=grid(128,256)
f=fbm(256,4,8)[:, :128]
w=0.55*(1-(y+1)/2)**0.5+0.02
shape=np.exp(-(x/(w+1e-3))**2*2.5)*smooth(-1.0,-0.6,-y)*smooth(-1,0.7,y)
a=np.clip(shape*(0.55+0.8*f)-0.15,0,1)
save(a,'aura_flame')

# 12 speed lines radial overlay 1024
x,y=grid(1024); r=np.sqrt(x*x+y*y); aa=np.arctan2(y,x)
rr=np.random.default_rng(31); acc=np.zeros_like(r)
for i in range(90):
    a0=rr.uniform(-np.pi,np.pi); w=rr.uniform(0.002,0.008); s=rr.uniform(0.55,0.9)
    da=np.angle(np.exp(1j*(aa-a0)))
    acc=np.maximum(acc,np.exp(-(da/w)**2)*smooth(s,s+0.25,r)*rr.uniform(0.4,1))
save(acc,'speed_lines')

# 13 shard
x,y=grid(128)
m=((np.abs(x)/0.35+np.abs(y)/1.0)<1).astype(float)
m=np.array(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1)))/255
save(m*(0.6+0.4*(x>0)),'shard')

# 14 slash thin line (for cross-screen streak)
x,y=grid(1024,64)
a=np.exp(-(y/0.12)**2)*(1-np.abs(x))**0.5+np.exp(-(y/0.03)**2)*(1-np.abs(x))**0.2
save(a,'slash_line')
