# Before/after preview of the Anim.lua sinking fix: ports the layer logic of step()
# (run, glide, hold) for the old and new code, runs a jump off a ledge, and draws a
# side view of a box R15 body for each.
import math, numpy as np
from PIL import Image, ImageDraw, ImageFont

def Rx(a): c,s=math.cos(a),math.sin(a); return np.array([[1,0,0,0],[0,c,-s,0],[0,s,c,0],[0,0,0,1]])
def Ry(a): c,s=math.cos(a),math.sin(a); return np.array([[c,0,s,0],[0,1,0,0],[-s,0,c,0],[0,0,0,1]])
def Rz(a): c,s=math.cos(a),math.sin(a); return np.array([[c,-s,0,0],[s,c,0,0],[0,0,1,0],[0,0,0,1]])
def R(v): x,y,z=(math.radians(a) for a in v); return Rx(x)@Ry(y)@Rz(z)
def T(p): m=np.eye(4); m[:3,3]=p; return m
Z=(0,0,0)
RIG = {
 'LowerTorso': (None,'Root',(0,2.1,0),(0,2.1,0),(2,0.4,1)),
 'UpperTorso': ('LowerTorso','Waist',(0,2.3,0),(0,3.1,0),(2,1.6,1)),
 'Head': ('UpperTorso','Neck',(0,3.9,0),(0,4.5,0),(1.2,1.2,1.2)),
 'RightUpperArm': ('UpperTorso','RightShoulder',(1.5,3.75,0),(1.5,3.3,0),(1,1.169,1)),
 'RightLowerArm': ('RightUpperArm','RightElbow',(1.5,2.8,0),(1.5,2.3,0),(1,1.05,1)),
 'RightHand': ('RightLowerArm','RightWrist',(1.5,1.85,0),(1.5,1.7,0),(1,0.3,1)),
 'LeftUpperArm': ('UpperTorso','LeftShoulder',(-1.5,3.75,0),(-1.5,3.3,0),(1,1.169,1)),
 'LeftLowerArm': ('LeftUpperArm','LeftElbow',(-1.5,2.8,0),(-1.5,2.3,0),(1,1.05,1)),
 'LeftHand': ('LeftLowerArm','LeftWrist',(-1.5,1.85,0),(-1.5,1.7,0),(1,0.3,1)),
 'RightUpperLeg': ('LowerTorso','RightHip',(0.5,2.0,0),(0.5,1.55,0),(1,1.217,1)),
 'RightLowerLeg': ('RightUpperLeg','RightKnee',(0.5,1.2,0),(0.5,0.75,0),(1,1.193,1)),
 'RightFoot': ('RightLowerLeg','RightAnkle',(0.5,0.3,0),(0.5,0.15,-0.05),(1,0.3,1.1)),
 'LeftUpperLeg': ('LowerTorso','LeftHip',(-0.5,2.0,0),(-0.5,1.55,0),(1,1.217,1)),
 'LeftLowerLeg': ('LeftUpperLeg','LeftKnee',(-0.5,1.2,0),(-0.5,0.75,0),(1,1.193,1)),
 'LeftFoot': ('LeftLowerLeg','LeftAnkle',(-0.5,0.3,0),(-0.5,0.15,-0.05),(1,0.3,1.1)),
}
COL = {'Head':(234,190,150),'UpperTorso':(150,86,44),'LowerTorso':(120,70,40)}
def colour(n):
    if n in COL: return COL[n]
    if 'Leg' in n or 'Foot' in n: return (110,70,44)
    return (234,190,150)

def runPose(ph, old):
    s,c=math.sin(ph),math.cos(ph); fR=max(0,c); fL=max(0,-c); hop=abs(math.sin(ph))
    return {'Root':(-12,7*s,0),'Waist':(-4-2*hop,-13*s,0),'Neck':(10+2*hop,6*s,0),
     'RightHip':(52*s+6,0,0),'LeftHip':(-52*s+6,0,0),'RightKnee':(-14-78*fR-22*fL,0,0),'LeftKnee':(-14-78*fL-22*fR,0,0),
     'RightAnkle':(18*s-6*fL,0,0),'LeftAnkle':(-18*s-6*fR,0,0),'RightShoulder':(-58*s+8,0,8),'LeftShoulder':(58*s+8,0,-8),
     'RightElbow':(82+14*max(0,s),0,0),'LeftElbow':(82+14*max(0,-s),0,0),'RightWrist':(-10,0,0),'LeftWrist':(-10,0,0),
     'RootPos':(0,(0.32*hop-0.22) if old else (0.14*hop+0.04),0)}
def glidePose(t):
    sw=math.sin(t*2.2)*6
    return {'Root':(-38,0,sw*0.5),'Waist':(-8,0,0),'Neck':(24,0,0),'RightShoulder':(0,0,88+sw),'LeftShoulder':(0,0,-88+sw),
     'RightElbow':(6,0,0),'LeftElbow':(6,0,0),'RightHip':(-14,0,6),'LeftHip':(-10,0,-6),'RightKnee':(-18,0,0),'LeftKnee':(-12,0,0),
     'RightAnkle':(-30,0,0),'LeftAnkle':(-30,0,0)}
# A stand-in for Roblox's default jump/fall: legs a little bent, arms out. Doesn't touch the Root.
ROBLOX_AIR = {'RightShoulder':(0,0,30),'LeftShoulder':(0,0,-30),'RightHip':(10,0,0),'LeftHip':(-4,0,0),'RightKnee':(-20,0,0),'LeftKnee':(-10,0,0)}
def lerp(a,b,f): return tuple(x+(y-x)*f for x,y in zip(a,b))
def same(a,b): return all(abs(x-y)<1e-6 for x,y in zip(a,b))

class Sim:
    def __init__(s, old): s.old=old; s.T={}; s.written={}; s.run=0; s.glide=0; s.phase=0; s.speed=0; s.air=False; s.since=0
    def layer(s, pose, w):
        js=[j for j in pose if j!='RootPos']
        if 'RootPos' in pose and 'Root' not in js: js.append('Root')
        for j in js:
            v=pose.get(j,Z)
            if j=='Root': v=tuple(v)+tuple(pose.get('RootPos',Z))
            cur=s.T.get(j, Z+Z if j=='Root' else Z)
            if s.old and j in s.written and same(cur, s.written[j]): cur=tuple(0 for _ in cur)
            if j=='Root' and len(cur)==3: cur=cur+Z
            if j!='Root' and len(v)==6: v=v[:3]
            nv=lerp(cur,v,w) if w<1 else v
            s.T[j]=nv; s.written[j]=nv
    def step(s, now, dt, vel, inAir, holding, roblox):
        # Roblox's animator: writes the joints its animation drives, leaves the rest.
        for j,v in roblox.items(): s.T[j]=v
        if not s.old:
            for j in list(s.written):
                if same(s.T[j], s.written[j]): s.T[j]=Z+Z if j=='Root' else Z
            s.written={}
        flat=math.hypot(vel[0],vel[2]); s.speed+=(flat-s.speed)*min(1,dt*10)
        if inAir and not s.air: s.air=True; s.since=now
        elif not inAir: s.air=False
        target=(min(1,max(0,(s.speed-1.5)/5))) if (not s.air and s.speed>1.5) else 0
        s.run+=(target-s.run)*min(1,dt*10)
        if s.run>0.01:
            s.phase+=dt*max(s.speed,6)/7.5*math.pi*2
            s.layer(runPose(s.phase,s.old), s.run)
        if s.old: falling = s.air and now-s.since>0.55 and vel[1]<-10; rate=6
        else: falling = s.air and now-s.since>0.9 and vel[1]<-35; rate=6 if falling else 20
        s.glide+=((1 if falling else 0)-s.glide)*min(1,dt*rate)
        if s.glide>0.01: s.layer(glidePose(now), s.glide)
        if holding:
            b=math.sin(now*1.7); st=math.sin(s.phase)*s.run
            s.layer({'RightShoulder':(12+1.5*b-14*st,0,6+0.8*b+3*s.run),'RightElbow':(18+b+20*s.run+8*max(0,st),0,0)},1)
        if s.old:  # old release(): undriven joints we wrote last frame go to rest
            pass
        return dict(s.T)

def parts(Tm):
    out={}
    for n,(par,j,piv,cen,size) in RIG.items():
        v=Tm.get(j,Z)
        if j=='Root':
            v6=v if len(v)==6 else tuple(v)+Z
            base=T((v6[3],v6[4],v6[5]))
            m=base@T(piv)@R(v6[:3])@T(tuple(-c for c in piv))
        else:
            m=out[par][0]@T(piv)@R(v)@T(tuple(-c for c in piv))
        out[n]=(m,cen,size)
    return out
T_=None

def ground(z):  # high ledge (8 studs) until z=-18 going forward (-Z), then low ground
    return 8.0 if z>-18 else 0.0

FPS=60; DT=1/FPS
def run(old):
    sim=Sim(old); frames=[]
    z=0; y=8.0; vy=0; inAir=False; t=0; jumped=False
    while t<3.4:
        moving = t<2.0
        vz=-16 if moving else 0
        if not jumped and t>=0.9: vy=50; inAir=True; jumped=True
        z+=vz*DT
        if inAir:
            vy-=196.2*DT; y+=vy*DT
            if y<=ground(z): y=ground(z); inAir=False; vy=0
        else:
            y=ground(z)
            if y<8 and z>-18: pass
        roblox = ROBLOX_AIR if inAir else {}
        Tm=sim.step(t,DT,(0,vy,vz),inAir,True,roblox)
        frames.append((t,z,y,Tm,inAir,sim.glide))
        t+=DT
    return frames

old=run(True); new=run(False)
W,H=1100,560; S=26  # px per stud
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',22) if __import__('os').path.exists('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf') else ImageFont.load_default()
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',16) if __import__('os').path.exists('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf') else ImageFont.load_default()
CUBE=np.array([[x,y,z] for x in(-.5,.5) for y in(-.5,.5) for z in(-.5,.5)])
FACES=[(0,1,3,2),(4,5,7,6),(0,1,5,4),(2,3,7,6),(0,2,6,4),(1,3,7,5)]

def draw_panel(d, ox, fr, title):
    t,z,y,Tm,inAir,gl=fr
    camz=z; cy=H*0.72
    def scr(p): return (ox+ 275 + (-(p[2]-camz))*S, cy-(p[1]-0)*S + (0))
    # ground profile
    pts=[]
    for k in range(-40,41):
        zz=camz+k*0.5; pts.append(scr((0,ground(zz)-max(0,0),zz)))
    for i in range(len(pts)-1):
        d.line([pts[i],pts[i+1]],fill=(70,120,60),width=4)
    # body
    polys=[]
    P=parts(Tm)
    world=T((0,y,z))
    for n,(m,cen,size) in P.items():
        M=world@m
        c=np.array(cen); sz=np.array(size)
        pts3=[(M@np.append(c+v*sz,1))[:3] for v in CUBE]
        for f in FACES:
            q=[pts3[i] for i in f]
            depth=sum(p[0] for p in q)/4
            nrm=np.cross(q[1]-q[0],q[2]-q[0])
            shade=0.65+0.35*abs(nrm[1]/ (np.linalg.norm(nrm)+1e-9))
            col=tuple(int(cc*shade) for cc in colour(n))
            polys.append((depth,[scr(p) for p in q],col))
    for dep,q,col in sorted(polys,key=lambda a:a[0]):
        d.polygon(q,fill=col,outline=(40,30,25))
    # where the feet should be: the floor under the character
    fy=scr((0,ground(z),z))[1]
    lowest=min(min((world@m@np.append(np.array(cen)+v*np.array(size),1))[1] for v in CUBE) for m,cen,size in P.values())
    gap=lowest-(ground(z) if not inAir else lowest)
    d.text((ox+20,18),title,fill=(20,20,20),font=font)
    if not inAir:
        sink=ground(z)-lowest
        msg = f"feet {sink:+.2f} studs into the ground" if sink>0.05 else "feet on the ground"
        d.text((ox+20,50),msg,fill=(180,40,30) if sink>0.05 else (40,120,40),font=small)
    else:
        d.text((ox+20,50),"in the air",fill=(80,80,80),font=small)
    if gl>0.05: d.text((ox+20,72),f"fall pose {int(gl*100)}%",fill=(180,40,30),font=small)

imgs=[]
for i in range(0,len(old),2):
    im=Image.new('RGB',(W,H),(214,232,244)); d=ImageDraw.Draw(im)
    for k,(fr,title) in enumerate([(old[i],"Before"),(new[i],"After")]):
        pi=Image.new('RGB',(W//2,H),(214,232,244)); draw_panel(ImageDraw.Draw(pi),0,fr,title); im.paste(pi,(k*W//2,0))
    d.line([(W//2,0),(W//2,H)],fill=(90,90,90),width=3)
    t=old[i][0]
    phase = "running" if t<0.9 else ("jump off the ledge" if old[i][4] or new[i][4] else ("landed, running" if t<2.0 else "standing, holding a tool"))
    d.text((20,H-34),f"{t:4.2f}s  {phase}   (tool in hand the whole time)",fill=(30,30,30),font=small)
    imgs.append(im)
imgs[0].save('/tmp/prev/jump.gif',save_all=True,append_images=imgs[1:],duration=33,loop=0)
# half speed copy
imgs[0].save('/tmp/prev/jump-half-speed.gif',save_all=True,append_images=imgs[1:],duration=66,loop=0)
print(len(imgs))
