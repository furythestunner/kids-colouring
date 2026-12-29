"""The computed pictures between the drawings: python mids.py part (0-3) [move]. Eighths between two drawings: 7 in the dance, 3 in the
jump, 1 in the turn. SKIP: pairs that move too far, there the drawing simply changes (the app does not play those of the jump)."""
from rl import *; import os,sys; os.makedirs('mid',exist_ok=True); torch.set_num_threads(1)
SKIP={('girl','turn',11),('girl','jump',7),('cat','jump',6),('cat','jump',7)}
# Flow scale 1 keeps the cape and brush whole on small moves, 0.25 follows long arm moves and the fast part of the turn.
FINE={('cat',m,i) for m in ('dance','jump') for i in range(8) if (m,i)!=('jump',1)}|{('girl','dance',i) for i in (3,4,5,6)}
SCALE={('cat','turn',i):.5 if i in (0,2,11) else 1. for i in range(16)}|{('girl','turn',i):.25 if i in (2,3,4,12) else 1. for i in range(16)}|{k:1. for k in FINE}
# Pairs that tear exactly halfway: the picture at 5/8 is whole, so it stands in.
TORN={('jump',1),('turn',11)}
J=[(w,'dance',i,(i+1)%8,q) for w in ('girl','cat') for i in range(8) for q in range(1,8)]
J+=[(w,'jump',i,(i+1)%8,q) for w in ('girl','cat') for i in range(8) for q in (2,4,6)]
J+=[(w,'turn',i,(i+1)%16,4) for w in ('girl','cat') for i in range(16)]
# The toss: only where the brush is in both drawings or in none (the brush in the air is a picture of its own), and not
# halfway: there the arms and the face came out torn.
J+=[(w,'toss',a,b,q) for w in ('girl','cat') for a,b in ((0,1),(2,3),(3,4),(5,0),(6,7)) for q in (2,6)]
if len(sys.argv)>2: J=[j for j in J if j[1]==sys.argv[2]]      # python mids.py 0 toss: this move only
for w,s,a,b,q in J[int(sys.argv[1])::4]:
    o=f'mid/{w}_{s}{a}_{b}_{q}.png'
    if (w,s,a) in SKIP: Image.open(f'in/{w}_{s}{a if q==2 else b}.png').save(o)
    else: img(mid(load(f'{w}_{s}{a}'),load(f'{w}_{s}{b}'),(5 if q==4 and (s,a) in TORN else q)/8,SCALE.get((w,s,a),.25))).save(o)
