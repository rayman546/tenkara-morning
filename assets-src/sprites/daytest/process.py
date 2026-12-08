import sys, numpy as np, glob, os
from PIL import Image
CELL=(48,64)
def key(im):
    a=np.array(im.convert("RGB")).astype(int)
    d=np.abs(a-np.array([255,0,255])).sum(axis=2)
    # background magenta varies; key by hue-ish: r high, b high, g low
    bg=(a[...,0]>140)&(a[...,2]>110)&(a[...,1]<90)
    out=np.dstack([a.astype(np.uint8),np.where(bg,0,255).astype(np.uint8)])
    return out
def bbox(m):
    ys,xs=np.where(m); return xs.min(),ys.min(),xs.max()+1,ys.max()+1
def frames(arr,n):
    m=arr[...,3]>0; cols=m.any(axis=0); runs=[];s=None
    for x,c in enumerate(cols):
        if c and s is None: s=x
        if not c and s is not None:
            if x-s>8: runs.append((s,x))
            s=None
    if s is not None: runs.append((s,len(cols)))
    return runs
def to_cell(sub):
    im=Image.fromarray(sub,"RGBA"); b=bbox(sub[...,3]>0); im=im.crop(b)
    sc=min((CELL[0]-2)/im.width,(CELL[1]-2)/im.height); nw,nh=max(1,round(im.width*sc)),max(1,round(im.height*sc))
    im=im.resize((nw,nh),Image.BOX)
    a=np.array(im); a[...,3]=np.where(a[...,3]>127,255,0)
    cell=Image.new("RGBA",CELL,(0,0,0,0)); cell.paste(Image.fromarray(a,"RGBA"),((CELL[0]-nw)//2,CELL[1]-nh-1))
    q=cell.convert("RGB").quantize(colors=20,method=Image.MEDIANCUT,dither=Image.NONE).convert("RGB")
    out=np.array(q); al=np.array(cell)[...,3]; out=np.dstack([out,al]); out[al==0]=0
    return Image.fromarray(out.astype(np.uint8),"RGBA")
os.makedirs("cells",exist_ok=True)
for path,tag,n in [(glob.glob("raw/*/*walk-a.png")[0],"walk_a",4),(glob.glob("raw/*/*walk-b.png")[0],"walk_b",4),(glob.glob("raw/*/*idle.png")[0],"idle",1)]:
    arr=key(Image.open(path)); runs=frames(arr,n); cells=[]
    for i,(x0,x1) in enumerate(runs):
        c=to_cell(arr[:,x0:x1]); c.save(f"cells/{tag}_{i}.png"); cells.append(np.array(c)[...,3]>0)
    diffs=[round(float(np.logical_xor(cells[i],cells[j]).sum())/max(1,np.logical_or(cells[i],cells[j]).sum()),3) for i in range(len(cells)) for j in range(i+1,len(cells))]
    print(tag,"frames found:",len(runs),"| silhouette difference between frame pairs (0=identical):",diffs)
