import numpy as np, math
def Rx(a):
    c,s=math.cos(a),math.sin(a); return np.array([[1,0,0,0],[0,c,-s,0],[0,s,c,0],[0,0,0,1.]])
def Ry(a):
    c,s=math.cos(a),math.sin(a); return np.array([[c,0,s,0],[0,1,0,0],[-s,0,c,0],[0,0,0,1.]])
def Rz(a):
    c,s=math.cos(a),math.sin(a); return np.array([[c,-s,0,0],[s,c,0,0],[0,0,1,0],[0,0,0,1.]])
def R(v): x,y,z=(math.radians(a) for a in v); return Rx(x)@Ry(y)@Rz(z)
def T(p): m=np.eye(4); m[:3,3]=p; return m
Z=(0,0,0)
CHAIN=[('Waist',(0,2.3,0)),('RightShoulder',(1.5,3.75,0)),('RightElbow',(1.5,2.8,0)),('RightWrist',(1.5,1.85,0))]
def grip_frame(pose, grip):
    m=np.eye(4)
    for j,p in CHAIN:
        m = m @ T(p) @ R(pose.get(j,Z)) @ T(tuple(-c for c in p))
    yaw,tilt,roll=grip
    return m @ T((1.5,1.7-0.15+0.1,0)) @ R((0,yaw,0)) @ R((tilt,0,0)) @ R((0,roll,0))
def tool(pose, grip, length=3.5):
    g=grip_frame(pose,grip)
    pos=g[:3,3]; d=g[:3,1]; edge=g[:3,0]  # +X of tool model = blade edge side (swords: width along X before roll)
    return pos, d, pos+d*length*1.3, g
def fmt(v): return '(' + ', '.join(f'{x:+.2f}' for x in v) + ')'
