"""Generates the prototype's art: art/boat.svg and art/skier_leans.svg.

Run `python tools/make_art.py` from anywhere. Standard library only. All art is
in centimetres, seen from above, bow / ski tip up, exported at 80 px per metre.
Prints the handle position of each skier frame; if the pose changes, paste them
into HANDLE_POINTS in slalom_prototype.gd.
"""
import math
from pathlib import Path

ART = Path(__file__).resolve().parent.parent / "art"

# --- Boat: the pylon is at (130, 305) in this 260 x 660 drawing ---------------
HEAD='<svg xmlns="http://www.w3.org/2000/svg" width="208" height="528" viewBox="0 0 260 660">\n'
HULL="M130 6 C172 18 226 108 242 236 C250 330 248 500 236 612 L24 612 C12 500 10 330 18 236 C34 108 88 18 130 6Z"
def person(x,y,shirt,hair):
    return (f'<ellipse cx="{x}" cy="{y}" rx="25" ry="14" fill="{shirt}"/>'
            f'<path d="M{x-20} {y-4} L{x-13} {y-30} M{x+20} {y-4} L{x+13} {y-30}" stroke="#d9a07a" stroke-width="8" stroke-linecap="round" fill="none"/>'
            f'<circle cx="{x}" cy="{y-2}" r="12" fill="{hair}"/>')
PYLON='<circle cx="130" cy="305" r="12" fill="#20262e"/><circle cx="130" cy="305" r="6" fill="#dfe5ea"/>\n'
def wheel(c): return f'<path d="M160 249 A17 9 0 0 1 194 249" fill="none" stroke="{c}" stroke-width="6" stroke-linecap="round"/>'

# A: modern tournament inboard, open bow, centre engine box
A=HEAD+f'''<rect x="40" y="600" width="180" height="50" rx="16" fill="#39434f"/>
<path d="M58 618H202M58 632H202" stroke="#566372" stroke-width="5" stroke-linecap="round"/>
<path d="{HULL}" fill="#f4f6f8"/>
<path d="M18 236 C10 330 12 500 24 612 L46 612 C34 500 32 340 38 250 C50 150 92 60 130 34 C168 60 210 150 222 250 C228 340 226 500 214 612 L236 612 C248 500 250 330 242 236 C226 108 172 18 130 6 C88 18 34 108 18 236Z" fill="#14305c"/>
<path d="M46 612 C34 500 32 340 38 250 M214 612 C226 500 228 340 222 250" fill="none" stroke="#e23b3b" stroke-width="8"/>
<path d="M130 72 C158 92 184 146 192 204 L68 204 C76 146 102 92 130 72Z" fill="#c3ccd5"/>
<path d="M130 104 C146 118 160 154 166 204 L94 204 C100 154 114 118 130 104Z" fill="#8b98a6"/>
<path d="M56 244 H204 C210 330 208 420 202 516 H58 C52 420 50 330 56 244Z" fill="#8b98a6"/>
<path d="M48 236 C80 204 180 204 212 236 L206 254 C176 228 84 228 54 254Z" fill="#26384d"/>
<path d="M62 234 C88 215 172 215 198 234" fill="none" stroke="#8fc4e6" stroke-width="5" stroke-linecap="round"/>
<rect x="60" y="462" width="140" height="50" rx="14" fill="#f4f6f8"/><path d="M107 466V508M153 466V508" stroke="#c3ccd5" stroke-width="4"/>
<rect x="153" y="262" width="48" height="50" rx="12" fill="#f4f6f8"/>
<rect x="60" y="274" width="42" height="80" rx="12" fill="#f4f6f8"/>
<rect x="96" y="324" width="68" height="104" rx="12" fill="#f4f6f8"/><rect x="106" y="334" width="48" height="84" rx="8" fill="#e23b3b"/>
<path d="M62 536H198L194 594H66Z" fill="#dde3e9"/>
{wheel("#20262e")}{person(177,284,"#e23b3b","#4a3222")}
{PYLON}</svg>'''


# --- Skier: 3D joints, rolled about the ski by the lean angle, seen from above --
J=dict(ff=(0,-12,6),fr=(0,24,6),kf=(7,-20,48),kr=(-6,8,46),hl=(-11,6,90),hr=(11,6,90),
       sl=(-20,14,140),sr=(20,14,140),el=(-17,-10,116),er=(17,-10,116),wl=(-8,-34,94),wr=(8,-34,94),hd=(0,8,165))
INSIDE_ELBOW=92   # visible boat-side elbow angle at full lean
def pose(lean,bulk):
    a=math.radians(lean); Q=dict(J)
    # The deeper the lean, the tighter the handle sits on the inside hip (the boat side, opposite the lean).
    t=min(abs(lean)/55,1); t=t*t*(3-2*t); sg=1 if lean>=0 else -1
    mix=lambda p,q:tuple(u+(v-u)*t for u,v in zip(p,q))
    for k,q in dict(wl=(-11*sg-7,-7,77),wr=(-11*sg+7,-7,77)).items(): Q[k]=mix(J[k],q)
    P={k:(x*bulk*math.cos(a)+z*math.sin(a),y) for k,(x,y,z) in Q.items()}
    if t>0:
        for side,ang in (('l' if sg>0 else 'r',INSIDE_ELBOW),('r' if sg>0 else 'l',160)):
            (sx,sy),(wx,wy)=P['s'+side],P['w'+side]
            dx,dy=wx-sx,wy-sy; n=math.hypot(dx,dy); off=n/2/math.tan(math.radians(ang/2))
            px,py=-dy/n,dx/n
            if py<0: px,py=-px,-py          # elbow points back, away from the boat
            e=((sx+wx)/2+px*off,(sy+wy)/2+py*off); o=P['e'+side]
            P['e'+side]=(o[0]+(e[0]-o[0])*t,o[1]+(e[1]-o[1])*t)
    return P
def skier(st,lean):
    b=st['bulk']; P=pose(lean,b); o=st.get('outline'); s=[]
    pt=lambda k:f'{P[k][0]:.1f} {P[k][1]:.1f}'
    def limb(ks,w,c): return ('M'+' L'.join(pt(k) for k in ks),w*b,c)
    hipc=st['shorts']
    limbs=[limb(('fr','kr','hl'),15,st['leg']),limb(('ff','kf','hr'),15,st['leg']),
           limb(('kr','hl'),19,hipc),limb(('kf','hr'),19,hipc)]
    torso=f"M{pt('hl')} L{pt('sl')} L{pt('sr')} L{pt('hr')} Z"
    arms=[limb(('sl','el','wl'),11,st['arm']),limb(('sr','er','wr'),11,st['arm'])]
    if lean>0: arms.reverse()               # boat-side arm is the upper one, drawn last
    hx,hy=(P['wl'][0]+P['wr'][0])/2,P['wl'][1]
    w=st['ski_w']
    ski=f'M0 -86 C{w*.75} -72 {w} -50 {w} -22 C{w} 20 {w*.8} 60 {w*.45} 84 L{-w*.45} 84 C{-w*.8} 60 {-w} 20 {-w} -22 C{-w} -50 {-w*.75} -72 0 -86Z'
    L=lambda d,w,c:f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w:.1f}" stroke-linecap="round" stroke-linejoin="round"/>'
    if o:
        s.append(f'<path d="{ski}" fill="{o}" stroke="{o}" stroke-width="10" stroke-linejoin="round"/>')
    s.append(f'<path d="{ski}" fill="{st["ski"]}"/><path d="M0 -80 C{w*.5} -70 {w*.72} -58 {w*.8} -46 L{-w*.8} -46 C{-w*.72} -58 {-w*.5} -70 0 -80Z" fill="{st["accent"]}"/>')
    s.append(f'<path d="M{-w*.5} 62H{w*.5}" stroke="{st["accent"]}" stroke-width="7"/>')
    if o:
        for d,wd,c in limbs+arms: s.append(L(d,wd+10,o))
        s.append(f'<path d="{torso}" fill="{o}" stroke="{o}" stroke-width="{24*b+10:.1f}" stroke-linejoin="round"/>')
    s.append(f'<ellipse cx="0" cy="-12" rx="8" ry="14" fill="#20262e"/><ellipse cx="0" cy="24" rx="8" ry="14" fill="#20262e"/>')
    s+= [L(*l) for l in limbs]
    s.append(f'<path d="{torso}" fill="{st["vest"]}" stroke="{st["vest"]}" stroke-width="{24*b:.1f}" stroke-linejoin="round"/>')
    # stripe down the back of the vest
    mid=lambda a,c:((P[a][0]+P[c][0])/2,(P[a][1]+P[c][1])/2+6)
    m1,m2=mid('hl','hr'),mid('sl','sr')
    if abs(lean)<15: s.append(f'<path d="M{m1[0]:.1f} {m1[1]:.1f} L{m2[0]:.1f} {m2[1]:.1f}" stroke="{st["accent2"]}" stroke-width="{9*b:.1f}" stroke-linecap="round"/>')
    s+= [L(*l) for l in arms]
    s.append(f'<path d="M{hx-17:.1f} {hy:.1f}H{hx+17:.1f}" stroke="{o or "#20262e"}" stroke-width="7" stroke-linecap="round"/>')
    r=st['head']; x,y=P['hd']
    s.append(f'<circle cx="{x:.1f}" cy="{y}" r="{r}" fill="{st["hair"]}"'+(f' stroke="{o}" stroke-width="5"' if o else '')+'/>')
    s.append(f'<path d="M{x-r*.62:.1f} {y-r*.62:.1f} A{r*.88:.1f} {r*.88:.1f} 0 0 1 {x+r*.62:.1f} {y-r*.62:.1f}" fill="none" stroke="#d9a07a" stroke-width="{r*.3:.1f}" stroke-linecap="round"/>')
    return '\n'.join(s),(hx,hy)

STYLE = dict(bulk=1.35,head=18,ski_w=13,ski='#f4f6f8',accent='#ffb71b',accent2='#14305c',vest='#ffb71b',shorts='#2f5fa8',leg='#d9a07a',arm='#d9a07a',hair='#4a3222')
FRAMES, MAX_LEAN, CELL_W, CELL_H = 13, 55, 340, 200

if __name__ == "__main__":
    ART.mkdir(exist_ok=True)
    (ART / "boat.svg").write_text(A + "\n", encoding="utf-8", newline="\n")
    cells, handles = [], []
    for i in range(FRAMES):
        lean = MAX_LEAN * (2 * i / (FRAMES - 1) - 1)
        body, (hx, hy) = skier(STYLE, lean)
        cells.append(f'<g transform="translate({CELL_W * i + CELL_W // 2} {CELL_H // 2})">\n{body}\n</g>')
        handles.append(f"Vector2({hx / 100:.2f}, {hy / 100:.2f})")
    w = CELL_W * FRAMES
    (ART / "skier_leans.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w * 0.8:.0f}" height="{CELL_H * 0.8:.0f}" '
        f'viewBox="0 0 {w} {CELL_H}">\n' + "\n".join(cells) + "\n</svg>\n", encoding="utf-8", newline="\n")
    print(", ".join(handles))
