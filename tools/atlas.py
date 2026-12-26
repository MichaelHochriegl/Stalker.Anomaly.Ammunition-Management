"""Generate one original cartridge per 50px tile. No third-party image inputs."""
from PIL import Image, ImageDraw, ImageFont
from labels import labels
from math import sin,cos,pi,sqrt,exp
import csv
K=4
atlas=Image.new('RGBA',(512*K,1024*K))
draw=ImageDraw.Draw(atlas)
# Projected length, base radius, projectile radius, exposed length, finish.
brass=(192,149,79)
gold=(198,158,92)
steel=(143,146,141)
olive=(132,131,84)
bronze=(174,127,83)
copper=(196,116,76)
black=(62,67,66)
blue=(78,145,176)
red=(185,57,38)
green=(95,142,87)
white=(210,209,187)
profiles={
    '9x18':(39,7.6,6.8,13,olive),'9x19':(42,7.4,6.7,14,brass),
    '9x21':(43,7.1,6.4,15,steel),'11.43x23':(40,8.2,7.5,14,gold),
    '7.62x25':(45,6.8,5,14,bronze),'357':(46,6.2,5.6,14,gold),
    '4.6x30':(48,4.7,2.7,13,steel),'5.7x28':(48,5,3.3,14,gold),
    '5.45x39':(52,4.6,2.8,17,olive),'5.56x45':(52,4.5,2.7,15,gold),
    '7.62x39':(50,5.7,3.9,14,olive),'7.92x33':(49,5.5,3.9,14,bronze),
    '7.62x51':(53,5,3.4,16,brass),'7.62x54':(52,5.4,3.4,17,olive),
    'pkm':(52,5.4,3.4,17,bronze),'9x39':(49,5.9,4.75,16,steel),
    '12.7x55':(49,6.7,5.7,17,bronze),'338_federal':(52,5.2,3.7,15,gold),
    '338_lapua':(54,5.2,3.6,18,brass),'magnum_300':(54,4.9,3.2,16,brass),
    '50_bmg':(54,5.1,3.7,18,bronze),'gauss':(45,7,5,10,steel)}
hulls={'12x70':red,'12x76':green,'20x70':(201,147,47),'23x75':(125,84,59),'23_eco':blue}
tips={'ap':black,'pbp':red,'pmm':(120,49,33),'ss190':green,'ss195':blue,'ep':white,
      'ps':black,'7h14':black,'7h1':white,'sp10':black,'pab9':black,'100':red}
def render(i,row):
    fam,sec=row['family'],row['section']
    quality=.54 if sec.endswith('verybad') else .78 if sec.endswith('bad') else 1
    kind=sec.removesuffix('_verybad').removesuffix('_bad')[5+len(fam):].strip('_')
    short=fam in ('9x18','9x19','9x21','11.43x23','357','7.62x25')
    shell=fam in hulls
    length,radius,neck,nose,case=profiles.get(fam,(42,7.1,7,0,brass))
    if shell:
        hull={'dart':blue,'bull':black,'barrikada':green,'buck_self':(172,113,55)}.get(kind,hulls[fam])
        if fam=='23x75': radius=8
    if quality<1: case=tuple((a+v)//2 for a,v in zip(case,(140,124,94)))
    angle=pi*.297 if not short else pi*.266
    u,v=sin(angle),cos(angle)
    left,top=i%10*50,i//10*50
    cx,cy=left+25,top+20
    def point(t,x):
        return (round((cx+u*t+v*x)*K),round((cy-v*t+u*x)*K))
    start=-(length/2)+radius*.22
    def surface(t):
        k=1
        color=case
        r=radius
        if shell:
            if t>11:
                color=hull
                k=.85+.15*cos(t*4)
            if 10.1<t<11: k=1.45
            if 11<t<11.65: k=.34
            if t>length-2: k=1.25 if t>length-1 else .6
            if t<1.6: r+=.85
            if 17<t<18 or 34<t<35: k=.4
        elif fam=='gauss':
            if 6<t<length-4:
                r-=.8
                color=blue if 14<t<27 else black
                if int(t)%4==0: color=steel
        else:
            body=length-nose
            if t>=body:
                z=(t-body)/nose
                r=neck*(sqrt(max(.02,1-z*z)) if short else max(.07,1-z**1.65))
                color=copper
                if z>.53 and kind in tips: color=tips[kind]
                if kind in ('hp_mag','hydro') and z>.77: color=black; r=max(3.2,r)
                if z<.075: k=.46
            else:
                r-=.2*t/body
                if neck<radius*.83:
                    if t>body-8:
                        r-=max(0,r-neck-.45)*min(1,(t-(body-8))/3.5)
                        if t<body-4.5: k=1.28
                        elif t<body-4: k=.69
                if t>body-1.6: k=.6 if t<body-1 else 1.38
                if t<1.7 and fam in ('7.62x54','pkm','357'): r+=.9
                if 1.65<t<3.6:
                    r-=.85
                    k=.42 if t<2.8 else .8
                if 3.6<=t<4.2 or 1.1<t<1.65: k=1.38
                if kind in tips and 4.3<t<5.35: color=tips[kind]
        return r,color,k
    # Draw strips on a projected cylinder with a brass rim and curved seams.
    for j in range(length*K,-1,-1):
        t=j/K
        r,color,k=surface(t)
        for h in range(-int(r*K),int(r*K)+1):
            x=h/K
            f=x/r
            z=sqrt(max(0,1-f*f))
            a=start+t-.22*z*r
            p=point(a,x)
            if abs(p[0]/K-cx)>23.8 or not top+1<=p[1]/K<top+49: continue
            glint=.78*exp(-((f+.42)/.24)**2)+.32*exp(-((f-.72)/.1)**2)
            light=k*(.29+z*.55-.2*f+glint)
            noise=sin(h*15.3+j*8.01)+cos(h*2.7+j*.57)
            if quality<1: light*=quality+.18*noise
            if abs(f)>.94: light=.19
            if t<.4: light=.28
            rgb=tuple(max(0,min(255,round(c*light+glint*27+noise*4))) for c in color)
            draw.rectangle((p[0],p[1],p[0]+1,p[1]+1),rgb)
    for f,color in [(1,(48,37,26)),(.90,(140,101,57)),(.64,(87,64,43)),(.38,(190,166,123))]:
        draw.polygon([point(start+radius*.24*f*sin(a*pi/16),radius*f*cos(a*pi/16)) for a in range(32)],color)
    calibre,load=labels(sec,fam)
    accent={'AP':'#ff967d','HP':'#92e2bb','SP-6':'#ff967d','AP SLUG':'#ff967d',
            'FMJ':'#ffdd92','SP-5':'#ffdd92'}.get(load,'#bbdff9')
    ink='#ff9786' if quality<.7 else '#ffc176' if quality<1 else '#f7f6ec'
    tag(left,top+25,load,accent,False)
    tag(left,top+37,calibre,ink,True)

fontfile='/usr/share/fonts/urw-base35/NimbusSansNarrow-Bold.otf'
font=ImageFont.truetype(fontfile,15*K)
def tag(x,y,text,ink,full):
    # Centre cap heights on pixel boundaries, preserving a gutter between cells.
    x0,y0,x1,y1=font.getbbox(text)
    mask=Image.new('L',(x1-x0,y1-y0))
    ImageDraw.Draw(mask).text((-x0,-y0),text,255,font=font)
    mask=mask.crop(mask.getbbox())
    width=min((44 if full else 34)*K,round(mask.width*9*K/mask.height))
    mask=mask.resize((width,9*K),Image.Resampling.LANCZOS)
    right=(x+49)*K
    left=(x+1)*K if full else right-width-4*K
    draw.rectangle((left,y*K,right-1,(y+12)*K-1),(13,16,17,234))
    atlas.paste(ink,((left+right-width)//2,(y+1)*K,(left+right+width)//2,(y+10)*K),mask)

with open('ammunition.csv') as file:
    rows=list(csv.DictReader(file))
    for i,row in enumerate(rows): render(i,row)
atlas=atlas.resize((512,1024),Image.Resampling.LANCZOS)
atlas.save('gamedata/textures/ui/amgt_cartridges.dds')
atlas.save('tools/atlas.png')

# Source-only scale check with a simulated top-left inventory stack counter.
sample=['9x19_fmj','9x19_pbp','9x19_ap','5.45x39_fmj','5.56x45_ap','7.62x54_7h14',
        '12x70_buck','12x76_dart','magnum_300','7.92x33_ap']
preview=Image.new('RGBA',(550,107),'#141617')
numbers=ImageFont.truetype(fontfile,13)
for j,name in enumerate(sample):
    i=next(i for i,row in enumerate(rows) if row['section']=='ammo_'+name)
    x,y=i%10*50,i//10*50
    for side,top in [(50,5),(36,64)]:
        tile=Image.new('RGBA',(50,50),'#343637')
        tile.alpha_composite(atlas.crop((x,y,x+50,y+50)))
        d=ImageDraw.Draw(tile)
        d.rectangle((0,0,19,12),'#171b1c')
        d.text((1,-1),'x'+str([45,8,15,60,30,7,10,5,20,12][j]),'#ffffff',font=numbers)
        preview.paste(tile.resize((side,side),Image.Resampling.LANCZOS),(j*54+7+(50-side)//2,top))

# Approximate weapon info using a 40-unit XML slot at 1.2 screen pixels per unit.
sheet=Image.new('RGBA',(550,202),'#1a171b')
d=ImageDraw.Draw(sheet)
d.text((12,6),'Ammo:   9x19 FMJ / HP / AP','#ccc9c9',font=ImageFont.truetype(fontfile,18))
for j,name in enumerate(sample[:3]):
    i=next(i for i,row in enumerate(rows) if row['section']=='ammo_'+name)
    x,y=i%10*50,i//10*50
    sheet.alpha_composite(atlas.crop((x,y,x+50,y+50)).resize((48,48),Image.Resampling.LANCZOS),(12+58*j,33))
sheet.paste(preview,(0,95))
sheet.save('tools/preview.png')
