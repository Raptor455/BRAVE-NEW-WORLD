import json,math,os,sys
from PIL import Image
import numpy as np
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','carte','monde')+'/'
J=json.load(open(R+'monde.json'));P=J['proj'];TW,TH,TS=J['tw'],J['th'],J['tuile']
cls=[ord(c)-48 for c in J['tuiles']]
LF=np.array(Image.open(R+'climat6.png'))[:,:,1]
sp0,cp0=math.sin(math.radians(P['lat0'])),math.cos(math.radians(P['lat0']))
def proj(lon,lat):
    r=math.pi/180;l=(lon-P['lon0'])*r;p=lat*r;sp,cp,cl=math.sin(p),math.cos(p),math.cos(l)
    k=math.sqrt(2/(1+sp0*sp+cp0*cp*cl));X=P['R']*k*cp*math.sin(l);Y=P['R']*k*(cp0*sp-sp0*cp*cl)
    return X-P['X0'],P['Y0']-Y
cache={}
def mask(ti,tj):
    k=(ti,tj)
    if k not in cache:
        f=R+'t/m_%d_%d.png'%(ti,tj)
        cache[k]=np.array(Image.open(f))[:,:,0]>127 if os.path.exists(f) else None
    return cache[k]
def land(x,y):
    ti,tj=int(x//TS),int(y//TS)
    if ti<0 or tj<0 or ti>=TW or tj>=TH: return None
    c=cls[tj*TW+ti]
    if c<2: return c==1
    m=mask(ti,tj)
    if m is not None: return bool(m[min(383,int((y-tj*TS)*2)),min(383,int((x-ti*TS)*2))])
    return LF[int(y//6),int(x//6)]>127
def near(x,y,want,rmax):
    # plus proche point (pas 0,5 km) de nature voulue
    for r in np.arange(.5,rmax+.01,.5):
        n=max(8,int(2*math.pi*r/.5))
        for i in range(n):
            a=2*math.pi*i/n;X,Y=x+r*math.cos(a),y+r*math.sin(a)
            if land(X,Y)==want: return X,Y,r
    return None
