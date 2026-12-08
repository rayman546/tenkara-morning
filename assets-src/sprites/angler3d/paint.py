import sys, numpy as np
from PIL import Image
IDS = {"skin":(255,0,0),"hair":(0,255,0),"hat":(0,0,255),"shirt":(255,255,0),"vest":(0,255,255),"pants":(255,0,255),"boots":(128,128,128),"rod":(255,128,0),"eye":(128,0,255),"belt":(128,255,128),"band":(255,128,128)}
# (shadow, base, light): shadows shift cooler/bluer, lights warmer
R = {"skin":((196,112,100),(240,176,130),(255,214,160)),"hair":((52,34,48),(90,56,44),(130,86,56)),"hat":((150,104,60),(210,166,90),(242,208,126)),
     "shirt":((166,150,170),(236,222,196),(255,246,220)),"vest":((46,64,60),(86,110,64),(128,150,84)),"pants":((62,72,70),(106,120,70),(148,158,92)),
     "boots":((44,28,40),(92,56,40),(136,88,56)),"rod":((70,44,36),(120,80,48),(170,120,70)),"eye":((20,16,30),(30,24,40),(30,24,40)),"belt":((40,28,36),(76,52,40),(110,78,52)),"band":((96,40,44),(150,60,56),(190,90,70))}
OUT = (30,20,32)
def paint(ids_p, light_p, W=64, H=64, k=4):
    ids = np.array(Image.open(ids_p).convert("RGBA")); lt = np.array(Image.open(light_p).convert("RGBA"))[...,:3].mean(2)
    lab = np.full((H,W),-1); band = np.zeros((H,W),int); names = list(IDS)
    for y in range(H):
        for x in range(W):
            blk = ids[y*k:(y+1)*k, x*k:(x+1)*k].reshape(-1,4); L = lt[y*k:(y+1)*k, x*k:(x+1)*k].reshape(-1)
            solid = blk[:,3] > 128
            if solid.sum() < k*k*0.45: continue
            votes = {}
            for p in blk[solid]:
                d = [sum(abs(int(p[i])-IDS[n][i]) for i in range(3)) for n in names]; n = int(np.argmin(d)); votes[n] = votes.get(n,0)+1
            lab[y,x] = max(votes, key=votes.get); v = L[solid].mean()
            band[y,x] = 0 if v < 120 else (1 if v < 200 else 2)
    img = np.zeros((H,W,4),np.uint8)
    for y in range(H):
        for x in range(W):
            if lab[y,x] >= 0: img[y,x] = (*R[names[lab[y,x]]][band[y,x]],255)
    solid = lab >= 0
    for y in range(H):
        for x in range(W):
            if solid[y,x]:
                for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
                    yy,xx = y+dy,x+dx
                    if not (0<=yy<H and 0<=xx<W) or not solid[yy,xx]:
                        base = np.array(R[names[lab[y,x]]][0])*0.45; img[y,x] = (*base.astype(np.uint8),255); break
    return Image.fromarray(img)
if __name__ == "__main__":
    import os; out = sys.argv[1]; RAW = sys.argv[2]; os.makedirs(out, exist_ok=True)
    NFR = {a: n for a, n in {"walk":6,"run":6,"cast":12}.items() if os.path.exists(f"{RAW}/ids_{a}_front_0.png")}; sheets = {}
    for anim,n in NFR.items():
        sheet = Image.new("RGBA",(64*n,64*3),(60,90,60,255))
        for r,d in enumerate(("front","back","side")):
            for f in range(n):
                im = paint(f"{RAW}/ids_{anim}_{d}_{f}.png", f"{RAW}/light_{anim}_{d}_{f}.png"); im.save(f"{out}/{anim}_{d}_{f}.png"); sheet.alpha_composite(im,(64*f,64*r))
        sheet.save(f"{out}/{anim}.png"); sheet.resize((sheet.width*3,sheet.height*3),Image.NEAREST).save(f"{out}/{anim}_x3.png")
