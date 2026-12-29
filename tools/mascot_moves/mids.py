"""3 pictures between each two drawings: python mids.py part (0-3). SKIP: pairs where the arm moves too far, there the drawing simply changes."""
from rl import *; import os,sys; os.makedirs('mid',exist_ok=True); torch.set_num_threads(1)
SKIP={('girl','jump',1),('girl','jump',7),('cat','jump',1),('cat','jump',6),('cat','jump',7)}
# Flow scale 1 keeps the cape and brush whole on small moves, 0.25 follows long arm moves.
FINE={('cat',m,i) for m in ('dance','jump') for i in range(8)}|{('girl','dance',i) for i in (3,4,5,6)}
J=[(w,s,i,q) for w in ('girl','cat') for s in ('dance','jump') for i in range(8) for q in (1,2,3)]
for w,s,a,q in J[int(sys.argv[1])::4]:
    b=(a+1)%8; o=f'mid/{w}_{s}{a}_{b}_{q}.png'
    if (w,s,a) in SKIP: Image.open(f'in/{w}_{s}{a if q==1 else b}.png').save(o)
    else: img(mid(load(f'{w}_{s}{a}'),load(f'{w}_{s}{b}'),q/4,1. if (w,s,a) in FINE else .25)).save(o)
