import numpy as np, fk, sys, json
rng=np.random.default_rng(1)
def solve(target_pos, target_dir, grip, waist=(0,0,0), prev=None, wrist_ok=35):
    tp=np.array(target_pos); td=np.array(target_dir); td/=np.linalg.norm(td)
    def cost(x):
        pose={'Waist':waist,'RightShoulder':(x[0],x[1],x[2]),'RightElbow':(x[3],0,0),'RightWrist':(x[4],0,0)}
        p,d,_,_=fk.tool(pose,grip)
        c=0.5*np.sum((p-tp)**2)+4*np.sum((d-td)**2)
        c+= 0.0004*(x[4]**2) + (0 if 0<=x[3]<=130 else 0.01*min(abs(x[3]),abs(x[3]-130))**2)
        c+= 0.00002*(x[1]**2) + (0 if abs(x[1])<=40 else 0.02*(abs(x[1])-40)**2)
        if prev is not None: c+=0.00003*np.sum((x-prev)**2)
        return c
    best=None
    for _ in range(4000):
        x=np.array([rng.uniform(-60,200),rng.uniform(-40,40),rng.uniform(-90,90),rng.uniform(0,120),rng.uniform(-wrist_ok,wrist_ok)])
        c=cost(x)
        if best is None or c<best[0]: best=(c,x)
    c,x=best; step=8.0
    while step>0.05:
        improved=False
        for i in range(5):
            for s in (step,-step):
                y=x.copy(); y[i]+=s; cy=cost(y)
                if cy<c: c,x,improved=cy,y,True
        if not improved: step/=2
    pose={'Waist':waist,'RightShoulder':tuple(x[:3]),'RightElbow':(x[3],0,0),'RightWrist':(x[4],0,0)}
    p,d,_,_=fk.tool(pose,grip)
    return [round(v) for v in x], c, p, d
if __name__=='__main__':
    jobs=json.loads(sys.argv[1])
    for j in jobs:
        x,c,p,d=solve(j['pos'],j['dir'],j['grip'],tuple(j.get('waist',(0,0,0))))
        print(j['name'], 'Shoulder',x[:3],'Elbow',x[3],'Wrist',x[4],'cost %.3f'%c,'hand',fk.fmt(p),'dir',fk.fmt(d))
