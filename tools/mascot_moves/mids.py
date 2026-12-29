"""3 pictures between each two drawings: python mids.py part (0-3). SKIP: pairs where the arm moves too far, there the drawing simply changes."""
from rl import *; import os,sys; os.makedirs('mid',exist_ok=True); torch.set_num_threads(1)
SKIP={('girl','jump',1),('girl','jump',7),('cat','jump',1),('cat','jump',6),('cat','jump',7)}
# Flow scale 1 keeps the cape and brush whole on small moves, 0.25 follows long arm moves.
FINE={('cat',m,i) for m in ('dance','jump') for i in range(8)}|{('girl','dance',i) for i in (3,4,5,6)}
J=[(w,s,i,(i+1)%8,q) for w in ('girl','cat') for s in ('dance','jump') for i in range(8) for q in (1,2,3)]
# The toss: only where the brush is in both drawings or in none (the brush in the air is a picture of its own), and not
# halfway: there the arms and the face came out torn.
J+=[(w,'toss',a,b,q) for w in ('girl','cat') for a,b in ((0,1),(2,3),(3,4),(5,0),(6,7)) for q in (1,3)]
if len(sys.argv)>2: J=[j for j in J if j[1]==sys.argv[2]]      # python mids.py 0 toss: this move only
for w,s,a,b,q in J[int(sys.argv[1])::4]:
    o=f'mid/{w}_{s}{a}_{b}_{q}.png'
    if (w,s,a) in SKIP: Image.open(f'in/{w}_{s}{a if q==1 else b}.png').save(o)
    else: img(mid(load(f'{w}_{s}{a}'),load(f'{w}_{s}{b}'),q/4,1. if (w,s,a) in FINE else .25)).save(o)
