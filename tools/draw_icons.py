#!/usr/bin/env python3
"""Draws the function button icons (fn_*) and fourteen of the menu pictures (menu_*) as SVG, in the mascot-style look,
and the tools of the scratch picture (rub_*).

Usage: python3 tools/draw_icons.py <out folder>. One SVG per icon; {W} and {H} are already filled in (144 x 144 for
fn_*, 300 x 300 for rub_*, 570 x 427 for menu_*: the @3x size). Render them in a browser with a transparent background and the bundled
Fredoka font, then scale to @1x and @2x. The other menu pictures (free, fill, assisted, parts, numbers, trace, pixel,
dots, hunt, digits, letters, count) and tool_* are Nano Banana art, not drawn here.
"""
import os
import sys
import math
import re
INK='#4E3036'
P=dict(cream=('#FFFDF6','#F1E3D0'),red=('#F98B86','#E8696B'),pink=('#FBB9C6','#F096AB'),blue=('#BFE0F6','#93C3E8'),
 yel=('#FFE79A','#F7CB66'),grn=('#BDE6B4','#8FCB93'),pur=('#D5BFF0','#B196DD'),ora=('#FBC07F','#F09A55'),wood=('#F2CFA0','#DBA871'),
 grey=('#DCD8E6','#B5AEC6'),night=('#565089','#3B3566'),mud=('#B98660','#94643F'),white=('#FFFFFF','#F3EDE6'))
defs=''.join(f'<linearGradient id="{k}" x1="0" y1="0" x2="0.35" y2="1"><stop offset=".45" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>' for k,(a,b) in P.items())
defs+='<linearGradient id="rain" x1="0" y1="0" x2="1" y2="0">'+''.join(f'<stop offset="{i/5}" stop-color="{c}"/>' for i,c in enumerate(['#F98B86','#FBC07F','#FFE79A','#A8DDA6','#A5D0F2','#C9AEEC']))+'</linearGradient>'
def p(d,f,w=4,x=''):return f'<path d="{d}" fill="url(#{f})" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {x}/>'
def l(d,w=4,c=INK,x=''):return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {x}/>'
def hi(d,w=4,o=.85):return l(d,w,'#fff',f'opacity="{o}"')
def c(x,y,r,f,w=4):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#{f})" stroke="{INK}" stroke-width="{w}"/>'
def r(x,y,w,h,rx,f,sw=4,x2=''):return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="url(#{f})" stroke="{INK}" stroke-width="{sw}" {x2}/>'
def g(s,t):return f'<g transform="{t}">{s}</g>'
def spark(x,y,s,f='yel'):
    k=s*.22;return p(f'M{x} {y-s}Q{x+k*.6} {y-k*.6} {x+s*.8} {y}Q{x+k*.6} {y+k*.6} {x} {y+s}Q{x-k*.6} {y+k*.6} {x-s*.8} {y}Q{x-k*.6} {y-k*.6} {x} {y-s}Z',f,1.8)
def star(x,y,R,f,w=4):
    q=[(x+(R if i%2==0 else R*.56)*math.sin(i*math.pi/5),y-(R if i%2==0 else R*.56)*math.cos(i*math.pi/5)) for i in range(10)]
    n=10;d=''
    for i in range(n):
        a,b,e=q[i-1],q[i],q[(i+1)%n]
        k=.32 if i%2==0 else .16
        s=(b[0]+(a[0]-b[0])*k,b[1]+(a[1]-b[1])*k);t=(b[0]+(e[0]-b[0])*k,b[1]+(e[1]-b[1])*k)
        d+=('M' if i==0 else 'L')+f'{s[0]:.1f} {s[1]:.1f}Q{b[0]:.1f} {b[1]:.1f} {t[0]:.1f} {t[1]:.1f}'
    return p(d+'Z',f,w)
HEART='M50 86C22 66 10 52 10 35C10 21 20 13 31 13C40 13 47 18 50 26C53 18 60 13 69 13C80 13 90 21 90 35C90 52 78 66 50 86Z'
def heart(f,w,t):return g(p(HEART,f,w),t)
def pencil(f,t):
    return g(p('M-8 -44Q-8 -50 0 -50Q8 -50 8 -44V-38H-8Z','pink',3.4)+r(-8,-38,16,7,1,'grey',3.4)+p('M-8 -31H8V26L0 44L-8 26Z',f,3.4)+p('M-8 26Q-4 22 0 26Q4 22 8 26L0 44Z','wood',3.4)+f'<path d="M-3 37.5L0 44L3 37.5Z" fill="{INK}"/>'+hi('M-3 -24V14',2.6,.6),t)
ARROW='M10 50L44 18Q52 12 52 24V35H80Q90 35 90 45V55Q90 65 80 65H52V76Q52 88 44 82Z'
def speaker():return p('M10 38Q10 34 14 34H28L48 17Q55 12 55 21V79Q55 88 48 83L28 66H14Q10 66 10 62Z','cream',5)+l('M29 36V64',3.4)+hi('M46 27V44',4)
def cs(a,b=0):return a
fn={
'food':p('M20 30H80V76Q80 90 66 90H34Q20 90 20 76Z','cream',4)+r(14,10,72,20,8,'red',4)+g(p('M52 0C40 -26 4 -34 -20 -16L-46 -30C-42 -14 -42 14 -46 30L-20 16C4 34 40 26 52 0Z','blue',3.6)+l('M20 -21Q10 0 20 21',3)+f'<circle cx="34" cy="-5" r="4" fill="{INK}"/>'+hi('M-8 -14Q2 -19 12 -18',4),'translate(49 60) scale(.5)')+''.join(f'<circle cx="{x}" cy="20" r="3" fill="{INK}"/>' for x in(34,50,66)),
'back':p(ARROW,'cream',5)+hi('M24 45L42 28',4)+hi('M58 42H78',4),
'next':g(p(ARROW,'cream',5),'translate(100 0) scale(-1 1)')+hi('M58 28L74 43',4)+hi('M22 42H42',4),
'home':p('M22 46V80Q22 88 30 88H70Q78 88 78 80V46L50 22Z','cream',5)+p('M66 16H77V34H66Z','ora',4)+p('M50 10Q53 10 56 13L91 44Q95 49 90 53Q85 56 81 53L50 27L19 53Q15 56 10 53Q5 49 9 44L44 13Q47 10 50 10Z','red',5)+heart('pink',12,'translate(35.5 50) scale(.29 .34)')+hi('M22 40L46 19',3.6),
'again':l('M70 22.5A34 34 0 1 0 80.8 64.4',23)+l('M70 22.5A34 34 0 1 0 80.8 64.4',13.5,'#FFFBF2')+p('M77 9Q80 5 82 10L94 36Q96 41 91 41L62 38Q56 37 60 33Z','cream',5),
'cancel':(lambda d:l(d,29)+l(d,19,'#FFFBF2')+hi('M27 27L42 42',4))('M27 27L73 73M73 27L27 73'),
'trash':p('M22 34H78L72 83Q71 90 64 90H36Q29 90 28 83Z','cream',5)+r(38,8,24,14,6,'cream',5)+r(13,20,74,15,7,'pink',5)+l('M41 48L42 76M59 48L58 76',5)+hi('M22 26H46',3.6),
'done':(lambda d:l(d,29)+l(d,19,'#FFFBF2')+hi('M22 50L38 66',4))('M20 54L42 75L80 28'),
'mirror':l('M50 8V92',4.5,INK,'stroke-dasharray="7 9"')+p('M41 50C40 26 28 14 16 18C4 22 6 46 22 50C10 54 10 78 22 82C34 85 41 70 41 50Z','pink',5)+p('M59 50C60 26 72 14 84 18C96 22 94 46 78 50C90 54 90 78 78 82C66 85 59 70 59 50Z','cream',5)+f'<circle cx="24" cy="33" r="6" fill="#fff" opacity=".9"/><circle cx="27" cy="68" r="5" fill="#fff" opacity=".9"/><circle cx="76" cy="33" r="6" fill="#F6B9C8"/><circle cx="73" cy="68" r="5" fill="#F6B9C8"/>',
'sound':speaker()+l('M67 36Q75 50 67 64',6)+l('M79 25Q95 50 79 75',6),
'sound_off':speaker()+(lambda d:l(d,16)+l(d,8,'#F58B88'))('M69 39L89 61M89 39L69 61'),
'zoom':l('M66 66L86 86',20)+l('M67 67L86 86',10.5,'#F4A9B8')+c(43,43,33,'cream',5)+c(43,43,22,'blue',4)+l('M33 43H53',7)+hi('M22 36Q26 25 36 21',4),
'parent':'',
'plus':(lambda d:l(d,33)+l(d,23,'#BDE6B4')+hi('M43 24V42H25',4))('M50 22V78M22 50H78'),
'minus':(lambda d:l(d,33)+l(d,23,'#BFE0F6')+hi('M24 45H60',4))('M22 50H78'),
'music':p('M87 26V66A13.5 11.5 0 1 1 78 55V26Z','cream',5)+p('M36 24L82 12Q87 11 87 16V32L45 43V74A13.5 11.5 0 1 1 36 63Z','cream',5)+l('M45 43L78 34',0)+hi('M43 29L78 20',3.6),
'heart':p(HEART,'red',5)+hi('M22 37Q22 26 32 24',5),
'star':star(50,54,46,'yel',5)+hi('M41 35L36 43',5),
'palette':p('M50 12C76 12 92 28 92 46C92 60 80 62 70 61C60 60 57 66 61 73C65 81 59 88 50 88C26 88 8 72 8 50C8 28 26 12 50 12Z','wood',5)+c(30,40,8,'red',3)+c(50,28,8,'yel',3)+c(71,38,8,'grn',3)+c(27,62,8,'blue',3)+hi('M20 34Q28 22 40 18',3.2),
}
# gear
t=''
for i in range(8):t+=g(r(-9,-44,18,20,5,'cream',5),f'translate(50 50) rotate({i*45})')
fn['parent']=t+c(50,50,31,'cream',5)+c(50,50,12,'pur',5)+hi('M30 42Q35 30 46 27',4)
fn['dice']=g(r(-36,-36,72,72,18,'cream',5)+''.join(f'<circle cx="{x}" cy="{y}" r="7" fill="{q}" stroke="{INK}" stroke-width="3"/>' for x,y,q in((-18,-18,'#F58B88'),(18,-18,'#93C3E8'),(0,0,'#F7CB66'),(-18,18,'#8FCB93'),(18,18,'#C9AEEC')))+hi('M-30 -14Q-30 -30 -14 -30',3),'translate(50 50) rotate(-10)')
# The five tools of the scratch picture (rub_*): each stands in what it takes away.
def heap(f):return p('M10 92Q8 80 22 78Q28 66 42 70Q54 60 66 70Q80 68 82 78Q94 82 90 92Z',f,4)
rub={
'night':r(8,20,66,66,12,'night',4.6)+l('M20 70Q26 46 40 56T62 38',11,'url(#rain)')+''.join(f'<circle cx="{x}" cy="{y}" r="{q}" fill="#FFF3C4"/>' for x,y,q in((20,32,2.8),(36,30,2),(60,72,2.6),(46,76,1.8)))+g(p('M-8 -40Q-8 -46 0 -46Q8 -46 8 -40V14H-8Z','wood',4)+p('M-8 14H8L0 34Z','grey',4)+hi('M-2.5 -36V4',3),'translate(72 38) rotate(38) scale(.74)'),
'pen':g(p('M-8 -44Q-8 -50 0 -50Q8 -50 8 -44V20H-8Z','wood',4.4)+p('M-8 20H8L0 46Z','grey',4.4)+hi('M-2.5 -40V10',3.4),'translate(50 50) rotate(42) scale(1.02)'),
'sand':heap('yel')+g(p('M-8 -52Q-8 -60 0 -60Q8 -60 8 -52L6 -18H-6Z','red',4.4)+r(-17,-20,34,14,4,'grey',4.4)+p('M-17 -6H17L22 26Q12 21 8 27Q0 21 -8 27Q-12 21 -22 26Z','cream',4.4)+l('M-7 2L-9 15M7 2L9 15',3)+hi('M-3 -51V-28',3),'translate(54 58) rotate(24) scale(.9)')+''.join(f'<circle cx="{x}" cy="{y}" r="2.4" fill="#B98660"/>' for x,y in((26,85),(74,84),(60,87))),
'snow':heap('white')+g(r(-5,-44,10,46,4,'wood',4.4)+p('M-15 -54H15Q19 -54 19 -49Q19 -44 15 -44H-15Q-19 -44 -19 -49Q-19 -54 -15 -54Z','red',4.4)+p('M-21 0H21V20Q21 38 0 44Q-21 38 -21 20Z','blue',4.6)+hi('M-12 8V22',4),'translate(54 53) rotate(24) scale(.84)')+l('M22 86H36M66 88H76',3.4,'#BFD9EE'),
'mud':heap('mud')+g(r(-34,-23,68,46,15,'yel',4.8)+''.join(f'<ellipse cx="{x}" cy="{y}" rx="{a}" ry="{b}" fill="#E0A94C"/>' for x,y,a,b in((-17,-6,5.5,4.5),(2,9,6,5),(19,-7,5,4),(-20,12,3.6,3),(20,12,3.6,3),(3,-12,3.4,2.8)))+hi('M-22 -15H-6',4),'translate(50 47) rotate(-14)')+c(20,20,7,'blue',3)+c(80,18,9,'blue',3)+c(66,9,5,'blue',2.6),
'fog':p('M8 92Q0 80 13 76Q14 64 27 68Q36 62 42 72Q54 74 50 92Z','white',4)+l('M78 46C96 40 96 10 72 12C52 14 50 34 40 46',14)+l('M78 46C96 40 96 10 72 12C52 14 50 34 40 46',6.5,'#D5BFF0')+g(p('M-6 -14H6L20 16H-20Z','grey',4.4),'translate(34 58) rotate(22)')+p('M54 62Q54 42 74 42Q96 42 96 62V78H54Z','red',4.8)+r(50,74,48,12,5,'pink',4.4)+c(62,87,7,'night',3.6)+c(88,87,7,'night',3.6)+hi('M63 58Q65 51 72 50',4),
}
def card(x,y,w,h,f,rot=0,extra=''):
    return g(r(-w/2,-h/2,w,h,9,f,3.6)+extra,f'translate({x} {y}) rotate({rot})')
def digit(t,x,y,s,fill):
    return f'<text x="{x}" y="{y}" font-family="Fredoka" font-weight="700" font-size="{s}" text-anchor="middle" fill="{fill}" stroke="{INK}" stroke-width="7" stroke-linejoin="round" paint-order="stroke">{t}</text>'
puzzle=lambda x,y,f,rot,tabs:''
def piece(f,t):
    # tab on top and right, notch left
    return g(p('M-22 -20H-7C-3 -20 -4 -24 -6 -27C-9 -34 9 -34 6 -27C4 -24 3 -20 7 -20H22V-7C22 -3 26 -4 29 -6C36 -9 36 9 29 6C26 4 22 3 22 7V22H-22V7C-22 3 -18 4 -15 6C-8 9 -8 -9 -15 -6C-18 -4 -22 -3 -22 -7Z',f,3.6)+hi('M-16 -13H-9',3.4),t)
def berry(s):
    seeds=''.join(f'<ellipse cx="{x}" cy="{y}" rx="1.5" ry="2.3" fill="#FFE79A"/>' for x,y in((-8,-2),(0,-4),(8,-2),(-4,6),(4,6),(0,14)))
    return g(p('M0 24C-14 18 -20 4 -17 -6C-14 -14 14 -14 17 -6C20 4 14 18 0 24Z','red',3)+seeds+p('M0 -8L-13 -7L-8 -14L-9 -20L0 -15L9 -20L8 -14L13 -7Z','grn',2.6),f'scale({s})')
# The chick of draw_objects.py, which cannot be imported here (it imports this file).
CHICK=(l('M40 84V94M34 94H45M60 84V94M55 94H66',5)+p('M46 14Q44 6 50 4Q52 8 51 12Q56 7 59 10Q57 14 54 16Z','yel',4.6)+p('M50 12C68 12 74 26 73 38C86 46 88 86 50 87C12 86 14 46 27 38C26 26 32 12 50 12Z','yel',5.6)
 +p('M24 54C14 56 10 66 14 74C24 74 30 68 31 60Z','yel',4.6)+p('M76 54C86 56 90 66 86 74C76 74 70 68 69 60Z','yel',4.6)+''.join(f'<ellipse cx="{x}" cy="33" rx="4" ry="4.8" fill="{INK}"/>' for x in(40,60))+p('M43 39L50 35L57 39L50 47Z','ora',3))
def wing(f1,f2,m):
    return g(p('M4 -6C10 -40 34 -52 46 -44C60 -34 48 -6 30 0C12 5 4 2 4 -6Z',f1,3.6)+p('M4 2C18 0 40 4 40 20C40 36 22 42 13 30C6 20 4 12 4 2Z',f2,3.6)+f'<circle cx="35" cy="-29" r="7" fill="#fff" opacity=".85"/><circle cx="24" cy="-14" r="4" fill="#fff" opacity=".85"/><circle cx="25" cy="21" r="5.5" fill="#fff" opacity=".85"/>',f'scale({m} 1)')
TRACK='M18 118H138C182 118 178 60 140 56S96 32 58 32'
menu={
'aquarium':r(20,14,150,114,22,'blue',4)+p('M22 104Q60 92 96 102T168 98V108Q168 126 150 126H40Q22 126 22 108Z','yel',3)+p('M42 106C32 86 52 78 42 56C62 74 50 86 56 106Z','grn',3)+p('M150 104C142 90 156 82 148 66C164 80 156 90 160 104Z','grn',3)+g(p('M52 0C40 -26 4 -34 -20 -16L-46 -30C-42 -14 -42 14 -46 30L-20 16C4 34 40 26 52 0Z','ora',3.6)+l('M20 -21Q10 0 20 21',3)+f'<circle cx="34" cy="-5" r="4" fill="{INK}"/>'+hi('M-8 -14Q2 -19 12 -18',4),'translate(100 54) scale(.8)')+g(p('M52 0C40 -26 4 -34 -20 -16L-46 -30C-42 -14 -42 14 -46 30L-20 16C4 34 40 26 52 0Z','pink',3.6)+l('M20 -21Q10 0 20 21',3)+f'<circle cx="34" cy="-5" r="4" fill="{INK}"/>'+hi('M-8 -14Q2 -19 12 -18',4),'translate(96 90) scale(-.5 .5)')+''.join(f'<circle cx="{x}" cy="{y}" r="{q}" fill="#fff" fill-opacity=".5" stroke="#fff" stroke-width="2.4"/>' for x,y,q in((152,44,5),(146,30,3.5),(48,40,4.5)))+hi('M34 34Q34 28 40 27',4.4),
'railway':l(TRACK,27)+l(TRACK,20,'#BFE0F6')+l(TRACK,13,'#B98660','stroke-dasharray="3.4 9" style="stroke-linecap:butt"')+l(TRACK,9)+l(TRACK,5,'#BFE0F6')
 +g(r(8,26,34,46,5,'red',4)+r(15,34,20,17,3,'blue',4)+r(4,19,42,9,4,'ora',4)+r(42,42,44,30,8,'blue',4)+p('M66 42V28L61 18H81L76 28V42Z','grey',4)+p('M86 64L96 80H82Z','ora',4)+r(4,70,84,9,4,'night',4)
 +''.join(c(x,82,q,'yel',4)+c(x,82,1.6,'night',2) for x,q in((22,11),(50,8),(70,8)))+c(84,54,4,'yel',3)+hi('M48 49H62',3.4),'translate(34 43) scale(.8)')
 +spark(24,26,10)+spark(170,28,8,'blue'),
'stickers':r(22,12,146,118,16,'blue',4)+p('M24 94Q64 70 108 88T166 80V114Q166 128 152 128H38Q24 128 24 114Z','grn',3)+p('M44 80H56V104H44Z','wood',3)+p('M50 24C66 24 74 34 72 46C84 54 78 82 62 82H38C22 82 16 54 28 46C26 34 34 24 50 24Z','grn',3.6)+g('<g stroke="#fff" stroke-width="17" stroke-linejoin="round" stroke-linecap="round" fill="#fff"><path d="M50 8C68 8 74 26 73 38C86 46 90 66 86 74C80 92 20 92 14 74C10 66 14 46 27 38C26 26 32 8 50 8ZM38 94H64"/></g>'+re.sub(r'(stroke-width=")([\d.]+)',lambda m:f'{m[1]}{float(m[2])*.8:.2f}',CHICK),'translate(76 22) rotate(6) scale(.98)')+spark(28,18,9)+spark(172,112,10),
'story':p('M95 46C76 30 42 28 14 36V122C42 114 76 116 95 130C114 116 148 114 176 122V36C148 28 114 30 95 46Z','red',4)+p('M95 42C78 28 48 26 22 32V112C48 106 78 108 95 122Z','cream',4)+p('M95 42C112 28 142 26 168 32V112C142 106 112 108 95 122Z','cream',4)+l('M36 56Q58 50 80 60M36 72Q58 66 80 76M36 88Q58 82 80 92',4,'#B196DD','opacity=".7"')+star(133,66,27,'yel',4)+f'<circle cx="125" cy="65" r="3" fill="{INK}"/><circle cx="141" cy="65" r="3" fill="{INK}"/>'+l('M128 73Q133 78 138 73',2.8)+spark(48,13,10)+spark(152,12,8,'blue'),
'pairs':card(48,72,62,80,'white',-5,digit('3',0,18,52,'#A5D0F2'))+card(143,72,62,80,'white',5,c(0,-22,9,'red',3)+c(-13,10,9,'yel',3)+c(13,10,9,'grn',3))+l('M80 72H111',11)+l('M80 72H111',5,'#C9AEEC')+spark(95,30,10)+spark(107,46,6,'blue'),
'paper':g(''.join(card(0,-46,58,78,f,a) for f,a in(('blue',-26),('pink',-9),('yel',9),('white',26))),'translate(88 108) rotate(0)').replace('translate(0 -46)','translate(0 0)') ,
'scratch':card(88,72,124,94,'night',-3,l('M-44 22C-24 -34 -14 34 6 -8S30 -20 44 -26',17,'url(#rain)')+''.join(f'<circle cx="{x}" cy="{y}" r="{q}" fill="#FFF3C4"/>' for x,y,q in((-46,-30,2.6),(-22,-36,1.8),(2,-34,2.6),(44,18,2.4),(20,32,2),(-14,36,2))))+g(r(-5.5,-52,11,56,5,'wood',3.6)+r(-6.5,2,13,8,2,'grey',3.4)+p('M-5 10H5L0 24Z','cream',3.4)+hi('M-1.5 -44V-14',2.6,.6),'translate(146 50) rotate(34)')+spark(26,20,9),
'mirror':g(wing('cream','white',1)+wing('pink','pur',-1)+l('M-2 -26Q-8 -44 -18 -48M2 -26Q8 -44 18 -48',3.4)+r(-5,-28,10,56,5,'wood',3.6),'translate(95 76) scale(1.16)')+l('M95 6V138',3,'#9B7FD0','stroke-dasharray="7 7"')+spark(26,26,10)+spark(166,122,8,'blue'),
'gallery':r(32,14,126,112,14,'wood',4)+r(46,28,98,84,7,'white',3.6)+p('M48 92Q70 74 96 88T142 84V104Q142 110 136 110H54Q48 110 48 104Z','grn',3)+c(68,50,11,'yel',3)+''.join(l(f'M{68+16*math.cos(a):.1f} {50+16*math.sin(a):.1f}L{68+20*math.cos(a):.1f} {50+20*math.sin(a):.1f}',3,'#F0A83F') for a in [i*math.pi/4 for i in range(8)])+l('M114 96V72',3.4)+''.join(c(114+10*math.cos(a),62+10*math.sin(a),7,'pink',2.6) for a in [i*2*math.pi/5-1.57 for i in range(5)])+c(114,62,5.5,'yel',2.6)+hi('M40 24H80',3.4,.6)+spark(172,30,10)+spark(18,110,8,'blue'),
'puzzle':piece('pink','translate(58 104) scale(1.1)')+piece('blue','translate(106.4 104) scale(1.1)')+piece('yel','translate(122 44) rotate(12) scale(1.0)')+spark(48,30,10)+spark(166,72,8,'blue'),
'memory':card(95,58,56,76,'pur',0,star(0,-14,14,'yel',3))+card(56,82,58,80,'white',-9,berry(1.05))+card(134,82,58,80,'white',9,berry(1.05))+spark(28,24,10)+spark(164,24,8,'blue'),
'balloons':l('M95 77Q114 75 118 101',3)+g(CHICK.replace('M76 54C86 56 90 66 86 74C76 74 70 68 69 60Z','M75 55C86 52 94 42 92 30C82 30 72 36 69 46Z'),'translate(66 82) scale(.58)')+p('M95 68L88 78H102Z','red',3.6)+p('M95 5C115 5 127 19 126 37C124 55 110 71 95 71C80 71 66 55 64 37C63 19 75 5 95 5Z','red',4)+hi('M75 36Q75 22 85 16',4.6)+spark(40,44,10)+spark(152,62,8,'blue'),
'maze':r(24,12,142,118,20,'grn',4)+l('M50 130V104H78V76H50V40H112V68H140V104H112',19)+l('M50 130V104H78V76H50V40H112V68H140V104H112',13,'#FFF6DF')+l('M50 122V104H78V76H50V40H112V68H140V104H126',3.4,'#F0A05A','stroke-dasharray="1 8"')+p('M93 113L88 88L100 97L109 82L118 97L130 88L125 113Z','yel',3.6)+f'<circle cx="109" cy="104" r="3.4" fill="#F58B88"/>'+spark(148,34,8),
'mix':p('M32 66C34 106 60 130 95 130S156 106 158 66Z','cream',4)+'<ellipse cx="95" cy="66" rx="63" ry="19" fill="url(#cream)" stroke="'+INK+'" stroke-width="4"/>'+'<ellipse cx="95" cy="68" rx="52" ry="13" fill="url(#ora)" stroke="'+INK+'" stroke-width="3"/>'+p('M62 10C72 24 78 32 78 41A16 16 0 0 1 46 41C46 32 52 24 62 10Z','red',3.6)+p('M128 10C138 24 144 32 144 41A16 16 0 0 1 112 41C112 32 118 24 128 10Z','yel',3.6)+hi('M54 42Q55 35 59 30',3.4)+hi('M120 42Q121 35 125 30',3.4)+l('M72 68Q95 58 95 68T118 68',3.4,'#FFE79A')+hi('M46 88Q52 106 66 114',3.6)+spark(95,26,9)+spark(174,48,7,'blue'),
'next':l('M8 34Q95 62 182 34',5)+''.join(l(f'M{x} {y}V{y+16}',3.4)+(p(f'M{x} {y+14}C{x+20} {y+14} {x+27} {y+26} {x+27} {y+40}S{x+20} {y+66} {x} {y+66}S{x-27} {y+54} {x-27} {y+40}S{x-20} {y+14} {x} {y+14}Z',f,4)+l(f'M{x-10} {y+17}Q{x-20} {y+40} {x-10} {y+63}M{x+10} {y+17}Q{x+20} {y+40} {x+10} {y+63}',2.4,INK,'opacity=".35"')+r(x-9,y+9,18,8,3,'cream',3.4)+r(x-8,y+62,16,8,3,'cream',3.4)) for x,y,f in((34,41,'red'),(95,48,'blue')))+l('M156 42V56',3.4)+f'<path d="M156 55C176 55 183 67 183 81S176 107 156 107S129 95 129 81S136 55 156 55Z" fill="#fff" fill-opacity=".55" stroke="{INK}" stroke-width="4" stroke-dasharray="8 7" stroke-linecap="round"/>'+spark(66,20,8)+spark(126,124,9,'yel'),
}
# paper fan: draw properly
menu['paper']=''.join(g(card(0,-y,58,80,f),f'translate(92 128) rotate({a})') for f,a,y in(('blue',-36,50),('pink',-13,53),('yel',10,56),('white',33,59)))+pencil('red','translate(136 88) rotate(38) scale(1.02)')+spark(24,24,10)+spark(172,30,7,'blue')
menu['pet']=l('M66 100V124M112 102V124',13)+l('M66 100V122M112 102V122',8,'#8FCB93')+p('M56 118H72V124Q82 124 82 132H56Z','red',3)+p('M102 118H118V124Q128 124 128 132H102Z','red',3)+l('M40 76Q24 70 20 54M146 72Q162 64 166 50',12)+l('M40 76Q24 70 20 54M146 72Q162 64 166 50',7,'#8FCB93')+p('M88 24C130 12 156 44 144 78C134 108 74 116 48 94C24 72 40 34 88 24Z','grn',4)+l('M60 88C46 70 58 42 84 38M126 44C136 60 128 84 108 92M74 96Q92 102 104 95',5,'#6DB37A')+''.join(f'<circle cx="{x}" cy="56" r="13" fill="#fff" stroke="{INK}" stroke-width="4"/><circle cx="{x+3}" cy="58" r="7" fill="{INK}"/><circle cx="{x+1}" cy="55" r="2.4" fill="#fff"/>' for x in (77,107))+l('M78 78Q92 92 106 78',4.5)+spark(24,24,9)+spark(168,24,7,'pink')
menu['dress']=(l('M95 30V20Q95 9 104 9Q113 9 112 17',5)+l('M95 30L62 45M95 30L128 45',6)+l('M95 30L62 45M95 30L128 45',3,'#DBA871')
 +p('M70 40Q72 52 95 54Q118 52 120 40L136 46L130 72L118 70L122 82Q146 104 150 126Q95 142 40 126Q44 104 68 82L72 70L60 72L54 46Z','pink',4)
 +p('M68 82Q95 92 122 82L124 74Q95 84 66 74Z','yel',3)+l('M80 96Q74 112 72 128M110 96Q116 112 118 128',3)+hi('M56 108Q50 114 49 120',4)
 +star(95,112,9,'yel',3)+spark(28,34,10)+spark(164,78,8,'blue'))
menu['treasure']=(g(star(0,0,32,'yel',4)+hi('M-8 -17L-12 -9',4),'translate(52 68) rotate(-12)')+heart('red',6,'translate(76 32) scale(.58)')
 +p('M8 130Q6 106 34 104Q50 84 76 90Q100 76 124 90Q150 86 160 104Q184 106 182 130Z','ora',4)+''.join(f'<circle cx="{x}" cy="{y}" r="2.6" fill="#B98660"/>' for x,y in((30,118),(56,108),(92,120),(120,106),(164,120)))
 +g(r(-5,-44,10,46,4,'wood',4)+p('M-15 -54H15Q19 -54 19 -49Q19 -44 15 -44H-15Q-19 -44 -19 -49Q-19 -54 -15 -54Z','red',4)+p('M-21 0H21V20Q21 38 0 44Q-21 38 -21 20Z','blue',4)+hi('M-12 8V22',4),'translate(148 70) rotate(22)')+spark(20,34,10)+spark(84,18,7,'blue'))
out={}
thinf=lambda v:re.sub(r'(stroke="#4E3036" stroke-width=")([\d.]+)',lambda m:m[1]+{'29':'26.4','33':'30','23':'20.5','16':'13.4','20':'17'}.get(m[2],f'{float(m[2])*.74:.2f}'),v)
for k,v in fn.items():
    v=thinf(v);out['fn_'+k]=(100,100,v)
for k,v in rub.items():
    v=thinf(v);out['rub_'+k]=(100,100,v)
thin=lambda v:re.sub(r'(stroke="#4E3036" stroke-width=")([\d.]+)',lambda m:m[1]+(f'{float(m[2])*.75:.2f}' if float(m[2])<5 else m[2]),v)
for k,v in menu.items():
    v=thin(v);out['menu_'+k]=(190,142,v)
if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    for k, (w, h, body) in out.items():
        W, H = (144, 144) if k.startswith('fn_') else (300, 300) if k.startswith('rub_') else (570, 427)
        with open(os.path.join(sys.argv[1], k + '.svg'), 'w', encoding='utf-8') as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{W}" height="{H}"><defs>{defs}</defs>{body}</svg>')
