"""Bake the extraction biomes at native world-pixel resolution."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2] / "assets"
SIZE = (640, 360)


def layer():
    image = Image.new("RGBA", SIZE)
    return image, ImageDraw.Draw(image)


def gradient(draw, stops):
    for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
        for y in range(y0, y1):
            t = ((y - y0) // 3 * 3) / (y1 - y0)
            rgb = tuple(round(a + (b - a) * t) for a, b in zip(c0, c1))
            draw.line((0, y, 639, y), fill=rgb)


def skyline(draw, rng, base, top, color, windows):
    for x in range(-12, 640, 13):
        w = rng.randrange(9, 20)
        y = base - rng.randrange(8, top)
        draw.rectangle((x, y, x + w, 360), color)
        draw.line((x + 3, y + 1, x + 3, y - rng.randrange(2, 14)), color)
        for yy in range(y + 5, base, 9):
            if rng.random() < .4:
                draw.line((x + 3, yy, x + 5, yy), windows)


def storm():
    sky, d = layer()
    rng = random.Random(252)
    gradient(d, [(0,(20,26,51)), (92,(44,47,75)), (176,(123,95,111)),
                 (226,(194,141,122)), (287,(107,118,139)), (360,(38,54,72))])
    # Broad irregular cumulonimbus shelves, with stepped sunset rims.
    for band, count, width, fill, rim in [
        (150, 28, 65, "#79697f", "#ae8890"), (115, 22, 91, "#494b67", "#71677d"),
        (66, 20, 96, "#34394f", "#51516c"), (12, 16, 129, "#242c43", "#42415c"),
    ]:
        for _ in range(count):
            x = rng.randrange(-width, 650)
            y = band + rng.randrange(-19, 16)
            w = rng.randrange(width // 2, width + 25)
            h = rng.randrange(4, 14)
            poly = [(x, y), (x+w//6, y-2), (x+w//3, y-h), (x+w//2, y-h-2),
                    (x+3*w//4, y-h//2), (x+w, y-1), (x+w-6, y+3), (x+w//4, y+4)]
            d.polygon(poly, fill)
            d.line([(x+w//4,y+4),(x+3*w//4,y+3),(x+w-7,y+2)], rim)
    for x,y in [(146,129),(462,104)]:
        bolt = [(x,y),(x-11,y+14),(x-6,y+14),(x-18,y+30),(x-13,y+29),(x-25,y+48)]
        d.line(bolt, "#a79abe", 2)
        d.line(bolt[2:5], "#d5c2cc")
        d.line([(x-12,y+21),(x-22,y+22),(x-28,y+30)], "#9d91af")
    skyline(d, rng, 274, 27, "#65677b", "#ae8992")
    return sky


def suspension():
    pic, d = layer()
    # Suspended roadway, folded concrete towers, and cable catenaries.
    for x in range(-170, 850, 320):
        y = 114
        d.polygon([(x-17,360),(x-8,y),(x-1,y-7),(x+9,y),(x+18,360),
                   (x+7,360),(x+3,y+38),(x-1,y+38),(x-7,360)], "#465368")
        d.line((x-7,y+4,x-12,350), "#788192", 2)
        d.line((x+3,y-3,x+6,y+41), "#8e8d9a", 2)
        d.line((x-5,y-7,x+7,y-7), "#ba9493")
        for offset in [-5, 1]:
            points = [(x+t,y + offset + round(74 * (1 - ((t-160)/160)**2))) for t in range(0,321,4)]
            d.line(points, "#536176", 2)
            for t in range(14,320,16):
                at = y+offset+round(74*(1-((t-160)/160)**2))
                d.line((x+t,at,x+t,218), "#697082")
        d.rectangle((x,218,x+320,222), "#565e71")
        d.line((x,217,x+320,217), "#99909c")
        for t in range(0,320,18):
            d.line([(x+t,224),(x+t+9,229),(x+t+18,224)], "#5b6275",2)
    for x,y,r in [(75,233,21),(294,201,26),(565,227,19)]:
        d.polygon([(x-3,325),(x-1,y),(x+1,y),(x+4,325)], "#637085")
        for angle in [-82,38,158]:
            a = math.radians(angle)
            dx, dy = math.cos(a), math.sin(a)
            d.polygon([(x,y),(round(x+dx*r),round(y+dy*r)),
                       (round(x+dx*r*.3-dy*2),round(y+dy*r*.3+dx*2))], "#83909b")
        d.ellipse((x-2,y-2,x+2,y+2), "#b5a1a2")
    return pic


def overpass():
    pic, d = layer()
    # Broken lower viaduct spans in silhouette, with repeating box trusses.
    for left,right,y in [(-60,119,282),(164,408,251),(450,700,279)]:
        d.line((left,y,right,y), "#303e50",5)
        d.line((left,y-2,right,y-2), "#76818a")
        for x in range(left,right-13,18):
            d.line([(x,y+1),(x+9,y+11),(x+18,y+1)], "#374455",3)
            d.line((x,y-6,x,y-2), "#647084")
        d.line((left,y-7,right,y-7), "#637084")
        for x in range(left+35,right,78):
            d.polygon([(x-13,y+12),(x+13,y+12),(x+6,y+23),(x+3,359),(x-6,359),(x-6,y+22)], "#364655")
            d.line((x-4,y+23,x-5,359), "#505969",2)
    for x in [46, 493]:
        d.line((x,280,x,186,x+48,186,x+48,280), "#394758",3)
        d.line((x,181,x+49,181), "#566075", 2)
        for i in range(0,48,8):
            d.line((x+i,186,x+i+5,181), "#616679")
        d.rectangle((x+12,187,x+37,196), "#344653")
        d.line((x+15,190,x+27,190), "#9a9b90")
        d.line((x+40,183,x+43,183), "#d5a169",2)
    return pic


def abyss():
    pic, d = layer()
    rng = random.Random(893)
    gradient(d, [(0,(12,20,41)),(115,(26,45,67)),(225,(47,86,96)),(360,(15,39,54))])
    for x,y,w in [(100,190,122),(438,182,117)]:
        dome=(x-w,y-66,x+w,y+72)
        d.ellipse(dome, "#233f53", "#406775",2)
        for span in [w-18,w-34,w//2,w//4]:
            d.arc((x-span,y-66,x+span,y+72),180,360, "#416573",2)
        d.arc((x-w,y-42,x+w,y+43),180,360, "#34596c",2)
        d.line((x-w,y,x+w,y), "#54838a",2)
        d.rectangle((x-w,y+3,x+w,359), "#274553")
        for t in range(x-w+4,x+w-3,13):
            d.line((t,y+22,t+4,y+22), "#527781")
    for x in range(-24,665,9):
        h = rng.randrange(12,57)
        w = rng.randrange(6,21)
        d.polygon([(x,0),(x+w,0),(x+w+3,12),(x+4,h),(x+2,h+3)], "#152b40")
        d.line((x+3,h,x+w+2,13), "#25495a")
    for _ in range(110):
        x,y = rng.randrange(640), rng.randrange(20,250)
        if rng.random()<.3:
            d.line((x,y,x+2,y), "#4a7482")
    return pic


def turbine():
    pic,d = layer()
    for x,y,r in [(113,228,62),(435,203,55)]:
        d.rectangle((x-r-8,y-r-8,x+r+8,359), "#1b3544")
        for rad,color in [(r+7,"#365666"),(r+4,"#132e3d"),(r,"#53717b"),(r-3,"#243e50"),(r-8,"#153140")]:
            d.ellipse((x-rad,y-rad,x+rad,y+rad),color)
        for i in range(14):
            a=i*math.tau/14
            def point(radius, angle):
                return (round(x+radius*math.cos(angle)),round(y+radius*math.sin(angle)))
            poly=[point(12,a),point(r*.73,a+.18),point(r-10,a+.45),
                  point(r-15,a+.58),point(r*.48,a+.31),point(12,a+.27)]
            d.polygon(poly, "#3b626c")
            d.line(poly[:3],"#65858a",2)
            d.line([point(r+2,a),point(r+4,a)],"#88a2a0",2)
        d.ellipse((x-12,y-12,x+12,y+12),"#385664","#7c9797",2)
        d.ellipse((x-5,y-5,x+5,y+5),"#80a9aa")
    for x,y in [(241,167),(566,138)]:
        d.polygon([(x-24,y),(x-14,y-13),(x+18,y-13),(x+30,y),(x+30,344),(x-24,344)],"#294754")
        d.polygon([(x-13,y-5),(x+13,y-5),(x+13,346),(x-13,346)],"#385b67")
        d.line((x+15,y+5,x+15,345),"#496f77",2)
        for yy in range(y+8,349,18):
            d.line((x-23,yy,x+28,yy),"#1c3947",3)
            d.line((x-9,yy+4,x+7,yy+4),"#729297")
    return pic


def conduits():
    pic,d = layer()
    for x,w,hi in [(22,18,98),(330,22,83),(608,15,123)]:
        d.rectangle((x-w,hi,x+w,359),"#142d3b")
        d.rectangle((x-w+4,hi,x+w-5,359),"#234750")
        d.rectangle((x-3,hi+4,x+3,359),"#3a777a")
        d.line((x-2,hi+5,x-2,359),"#62a6a1")
        for yy in range(hi,360,31):
            d.rectangle((x-w-3,yy,x+w+3,yy+6),"#193542")
            d.line((x-w-3,yy,x+w+3,yy),"#42616c",2)
            d.line((x+w-4,yy+3,x+w-2,yy+3),"#8aada9")
    for x,y,w in [(35,279,155),(344,257,195),(610,268,61)]:
        pts=[(x,y),(x+24,y),(x+36,y-12),(x+w-21,y-12),(x+w,y+8)]
        d.line(pts,"#18333f",9)
        d.line([(a,b-3) for a,b in pts],"#487278",2)
        for u in range(x+44,x+w-20,16):
            d.rectangle((u,y-17,u+3,y-7),"#2e505b")
    return pic


def furnace():
    pic,d = layer()
    rng = random.Random(463)
    for x in [63,321,551]:
        y = rng.randrange(142,179)
        d.polygon([(x-42,y),(x-21,y-27),(x+23,y-27),(x+41,y),(x+30,y+80),(x+18,y+98),(x-26,y+98)], "#41393c")
        d.rectangle((x-27,y+2,x+29,y+57),"#533e3c")
        for yy in [y,y+30,y+60]:
            d.rectangle((x-40,yy,x+40,yy+5),"#252e34")
            d.line((x-36,yy+1,x+36,yy+1),"#776052")
        d.polygon([(x-22,y+38),(x+19,y+38),(x+15,y+49),(x-11,y+51)],"#c37948")
        for j in range(7):
            xx=x-15+j*4
            d.polygon([(xx,y+48),(xx+3,y+47),(xx+8,360),(xx+3,360)], rng.choice(["#c47541","#a85739","#ed9c54"]))
        for j in range(16):
            xx = x + rng.randrange(-26, 28)
            yy = y + rng.randrange(24, 128)
            d.line((xx,yy,xx+1,yy-2),"#dd9661")
        for xx in [x-23,x+18]:
            for yy in range(-5,y-24,7):
                d.ellipse((xx,yy,xx+4,yy+8),outline="#464145",width=2)
    return pic


def tiles(cryo):
    pic=Image.new("RGBA",(64,96))
    d=ImageDraw.Draw(pic)
    rng=random.Random(593 if cryo else 710)
    dark,shade,base,light,hot = (("#183343","#315464","#486b78","#84a7ad","#80dfd6") if cryo else
                                ("#24313c","#3a4a56","#59636b","#8c9493","#d7ac68"))
    for row in range(6):
        y=row*16
        d.rectangle((0,y,63,y+15),base)
        d.line((0,y,63,y),light,2)
        d.line((0,y+13,63,y+13),shade,2)
        d.line((0,y+15,63,y+15),dark)
        for x in range(0,64,16):
            d.line((x,y+2,x,y+12),shade)
            d.point((x+2,y+3),light)
            if row==0:
                for _ in range(8):
                    u,v=x+rng.randrange(2,15),y+rng.randrange(2,9)
                    d.line((u,v,u+1,v),rng.choice([light,shade]))
                if cryo:
                    d.line([(x+3,y+9),(x+9,y+9),(x+12,y+6)],hot)
                else:
                    if x!=32:
                        d.line((x+1,y+5,x+12,y+5),hot,2)
                    d.line([(x+5,y+10),(x+7,y+8),(x+9,y+11),(x+13,y+10)],dark)
            elif row==1:
                d.rectangle((x,y+3,x+15,y+12),dark)
                for xx in range(x-2,x+15,6):
                    d.line([(xx,y+8),(xx+2,y+4),(xx+5,y+4),(xx+7,y+8),(xx+5,y+12),(xx+2,y+12),(xx,y+8)],shade if cryo else base)
                if cryo:
                    d.line((x + 3, y + 4, x + 5, y + 4), hot)
            elif row==2:
                d.rectangle((x,y+4,x+15,y+11),dark)
                d.line((x,y+11,x+9,y+4,x+15,y+10),light,2)
                d.line((x+2,y+13,x+5,y+13),hot)
            elif row==3:
                for xx in range(x+2,x+15,4):
                    d.line((xx,y+3,xx,y+12),shade,2)
                    d.line((xx+1,y+3,xx+1,y+12),light)
            elif row==4:
                face = shade if cryo else ["#476071","#8f6850","#486274","#687979"][x//16]
                d.rectangle((x+1,y+2,x+14,y+13),face)
                for xx in range(x+3,x+14,4):
                    d.line((xx,y+4,xx,y+11),dark)
                d.line((x+3,y+3,x+8,y+3),hot)
            else:
                for i in range(4):
                    u=x+rng.randrange(1,11)
                    h=rng.randrange(3,10)
                    d.polygon([(u,y+13),(u+2,y+13-h),(u+5,y+11-h),(u+7,y+13)],shade)
                    d.line((u+2,y+13-h,u+5,y+11-h),hot if cryo else light)
    return pic


def sunset_sky():
    pic, d = layer()
    gradient(d, [(0,(37,34,63)), (85,(92,55,79)), (163,(183,91,82)),
                 (225,(224,143,93)), (282,(125,83,88)), (360,(59,53,68))])
    d.ellipse((402,119,461,177), "#e9a36d")
    rng = random.Random(409)
    for _ in range(43):
        x, y = rng.randrange(-70,640), rng.randrange(26,185)
        w = rng.randrange(32,126)
        color = "#725166" if y < 110 else "#c18079"
        d.polygon([(x,y+3),(x+w//3,y),(x+w-11,y),(x+w,y+2),(x+w//2,y+4)],color)
    return pic


def rail_mountains():
    pic,d = layer()
    rng = random.Random(910)
    for base, amplitude, stone, rim in [(212,27,"#896477","#a47b82"),(246,39,"#604e65","#816372")]:
        points = [(x, round(base + amplitude * math.sin(x * math.tau / 320.0)
                            + 7 * math.sin(x * math.tau / 80.0))) for x in range(0,641,8)]
        d.polygon(points + [(640,360),(0,360)], stone)
        for i in range(1,len(points)-1):
            if points[i][1] < points[i-1][1]:
                d.line(points[i-1:i+1],rim,2)
        for x in range(8,640,28):
            y = points[x//8][1] + rng.randrange(10,30)
            d.line([(x,y),(x+5,y-2),(x+11,y-2)],rim)
    for x in range(0,641,80):
        d.line((x,239,x,276),"#514c61",2)
        d.line((x-5,242,x+5,242),"#514c61",2)
        d.line([(x,243),(x+36,249),(x+56,248),(x+80,243)],"#5a5064")
    return pic


def convoy_near():
    pic,d = layer()
    for x in range(-12,650,80):
        d.rectangle((x,279,x+72,306),"#373849","#705b66")
        d.line((x+2,279,x+70,279),"#a4776e",2)
        for rib in range(x+5,x+70,7):
            d.line((rib,283,rib,301),"#514652",2)
        d.rectangle((x+7,284,x+20,287),"#9a705e")
        for wheel in (x+13,x+58):
            d.ellipse((wheel-5,303,wheel+5,313),"#292d3d","#565161")
    d.rectangle((0,312,639,318),"#363749")
    for x in range(0,641,16):
        d.line([(x,318),(x+8,327),(x+16,318)],"#4b4252",2)
    for x in (99,419):
        d.polygon([(x-5,360),(x-3,177),(x+3,177),(x+7,360)],"#383849")
        d.line((x-2,179,x-2,359),"#665563")
        d.rectangle((x,175,x+75,182),"#3e3c4c")
        for offset in range(4,73,9):
            d.line((x+offset,181,x+offset+5,176),"#826969")
        d.rectangle((x+51,183,x+60,203),"#332f3f","#70545e")
        d.rectangle((x+53,187,x+58,190),"#e8a46a")
    return pic


def orbit_stars():
    pic,d = layer()
    gradient(d, [(0,(9,13,32)),(125,(21,25,53)),(244,(37,43,79)),(360,(43,61,93))])
    rng = random.Random(501)
    for _ in range(330):
        x,y = rng.randrange(640),rng.randrange(310)
        d.point((x,y),rng.choice(["#526084","#8393b0","#9087ab","#c4cad7"]))
    for x,y in [(87,84),(471,69),(322,141),(570,106)]:
        d.line((x-2,y,x+2,y),"#899dc0")
        d.line((x,y-2,x,y+2),"#899dc0")
        d.point((x,y),"#e3e3e8")
    d.ellipse((144,111,162,129),"#8f8da5")
    d.ellipse((149,108,166,126),"#1a2142")
    return pic


def earth_horizon():
    pic,d = layer()
    def horizon(x):
        return round(208 - 30 * math.cos((x-320)*math.tau/640))
    for y in range(165,360):
        for x in range(0,640,4):
            depth = y - horizon(x)
            if depth < -5:
                continue
            if depth < 0:
                color = "#394971"
            elif depth < 3:
                color = "#92cdd7"
            elif depth < 8:
                color = "#568cac"
            else:
                contour = (math.sin(x*math.tau/160 + depth/14)
                           + math.cos(x*math.tau/80 - depth/9)
                           + .5*math.sin(x*math.tau/320 + depth/5))
                color = "#789cae" if contour > 1.53 else "#4c849b" if contour > .8 else "#385e86" if contour > -.7 else "#31466c"
            d.line((x,y,x+3,y),color)
    return pic


def spire_near():
    pic,d = layer()
    for x,y in [(64,90),(377,128),(586,76)]:
        d.polygon([(x-16,360),(x-13,y+25),(x-3,y+18),(x-2,y),(x+2,y),
                   (x+3,y+18),(x+13,y+25),(x+17,360)],"#262d4c")
        d.line((x-10,y+27,x-10,359),"#5b577b",2)
        for yy in range(y+32,360,26):
            d.polygon([(x-22,yy+7),(x-13,yy),(x+13,yy),(x+22,yy+7),
                       (x+16,yy+11),(x-16,yy+11)],"#373954","#636580")
            d.line((x-13,yy+3,x-5,yy+3),"#78a7b1")
            d.line((x+7,yy+6,x+11,yy+6),"#a391ba")
    for x in (133,453):
        # Tether fixtures carry folding solar arrays on either side.
        d.line((x,20,x+18,170),"#646589",2)
        d.line((x+7,63,x+11,104),"#9ca0b0",3)
        for sign in (-1,1):
            pts=[(x+7+sign*5,75),(x+7+sign*45,68),(x+10+sign*45,83),(x+10+sign*5,89)]
            d.polygon(pts,"#353e68","#6b7295")
            for n in range(1,6):
                dx = sign * n * 7
                d.line((x+7+dx,75-n,x+10+dx,89-n),"#58628d")
    return pic


def sector_tiles(orbital):
    pic=Image.new("RGBA",(64,96))
    d=ImageDraw.Draw(pic)
    dark,mid,face,rim,signal = (("#222a44","#404361","#626580","#a0a1b3","#8de5df") if orbital else
                                ("#312e3c","#53434a","#856054","#b68a69","#f1bd65"))
    for row in range(6):
        y=row*16
        d.rectangle((0,y,63,y+15),mid)
        for x in range(0,64,16):
            d.rectangle((x+1,y+1,x+14,y+12),face)
            d.line((x,y,x+15,y),rim)
            d.line((x,y+14,x+15,y+14),dark,2)
            if row in (1,2):
                d.rectangle((x,y+3,x+15,y+11),dark)
                d.line([(x,y+11),(x+8,y+3),(x+15,y+11)],face,2)
                d.point((x+8,y+4),rim)
            elif row==4:
                for u in (3,7,11):
                    d.line((x+u,y+3,x+u,y+11),dark,2)
                d.line((x+2,y+2,x+7,y+2),signal)
            elif orbital:
                d.line([(x+1,y+9),(x+5,y+9),(x+10,y+4),(x+14,y+4)],dark)
                d.line((x+5,y+9,x+8,y+6),signal)
                d.point((x+12,y+11),rim)
            else:
                for u in (2,8):
                    d.polygon([(x+u,y+4),(x+u+3,y+4),(x+u+6,y+9),(x+u+3,y+9)],mid if row==3 else signal)
                d.point((x+13,y+11),rim)
    return pic


def main():
    for name,image in [
        ("backgrounds/sec01_furnace_far",furnace()),("backgrounds/sec02_storm_sky",storm()),
        ("backgrounds/sec02_suspension_mid",suspension()),("backgrounds/sec02_overpass_near",overpass()),
        ("backgrounds/sec03_abyss_sky",abyss()),("backgrounds/sec03_turbine_mid",turbine()),
        ("backgrounds/sec03_conduit_near",conduits()),("tiles/sec02_viaduct",tiles(False)),
        ("tiles/sec03_cryo",tiles(True)),
        ("backgrounds/sec04_sunset_sky",sunset_sky()),("backgrounds/sec04_rail_mountains",rail_mountains()),
        ("backgrounds/sec04_convoy_near",convoy_near()),("tiles/sec04_convoy",sector_tiles(False)),
        ("backgrounds/sec05_orbit_stars",orbit_stars()),("backgrounds/sec05_earth_horizon",earth_horizon()),
        ("backgrounds/sec05_spire_near",spire_near()),("tiles/sec05_orbital",sector_tiles(True)),
    ]:
        image.save(ROOT / (name + ".png"), optimize=True)


if __name__ == "__main__":
    main()
