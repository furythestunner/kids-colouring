import torch, numpy as np; from PIL import Image
from rv.IFNet_HDv3 import IFNet
torch.set_num_threads(2); D=torch.device('cpu'); N=IFNet(D)
print(N.load_state_dict({k.replace('module.',''):v for k,v in torch.load('rv/flownet.pkl',map_location='cpu',weights_only=True).items()},False)); N.eval()
from rv.warplayer import warp
def load(n):
    a=torch.from_numpy(np.asarray(Image.open(f'in/{n}.png')).copy()).float().permute(2,0,1)[None]/255
    a=torch.nn.functional.pad(a,(0,224,0,224)); rgb=a[:,:3]*a[:,3:]+(1-a[:,3:])*torch.tensor([0,.78,0]).view(1,3,1,1); pm=torch.cat([a[:,:3]*a[:,3:],a[:,3:]],1); return rgb,pm
@torch.inference_mode()
def mid(A,B,t=.5,s=1.):
    """hard choice between the two drawings at each point, so nothing is half transparent"""
    fl,m,_=N(torch.cat((A[0],B[0]),1),t,[8/s,4/s,2/s,1/s]); f=fl[3]; m=((torch.nn.functional.avg_pool2d(m,9,1,4)-.5)*8+.5).clamp(0,1)
    o=warp(A[1],f[:,:2],D)*m+warp(B[1],f[:,2:4],D)*(1-m); return clean(o[:,:,:800,:800])
def clean(o):
    from scipy import ndimage as nd
    a=o[0,3].numpy(); l,n=nd.label(a>.35)
    if n>1: z=np.bincount(l.ravel()); z[0]=0; k=nd.binary_dilation(l==z.argmax(),iterations=2); o=o*torch.from_numpy(k).float()   # loose scraps go
    return o
def img(p): 
    a=p[0].permute(1,2,0).clamp(0,1).numpy(); al=a[...,3:]; return Image.fromarray((np.concatenate([np.where(al>0,a[...,:3]/np.maximum(al,1e-3),0).clip(0,1),al],2)*255).round().astype('uint8'))
