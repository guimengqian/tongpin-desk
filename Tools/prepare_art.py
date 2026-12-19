"""Render both macOS scenes from one layered drawing of 多栋."""
import os
from functools import lru_cache
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET

from AppKit import NSImage
from Foundation import NSData
from PIL import Image, ImageFilter
import objc

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "Concepts"
CHARACTER = os.environ.get("BD_CHARACTER", "dong")
OUT = ROOT / "Resources" / ("" if CHARACTER == "dong" else f"Characters/{CHARACTER}")
PAW_COLOR = {"dong":"#fff", "nailong":"url(#nailong-skin)", "usagi":"#fff3ca"}[CHARACTER]
CLOSED_EYES = {"dong":"M98 228 Q155 258 222 223 M274 213 Q335 241 400 198", "nailong":"M203 190 Q226 212 249 190 M322 201 Q341 220 360 201", "usagi":"M207 279 Q223 294 239 279 M305 279 Q321 294 337 279"}[CHARACTER]
# Each rig keeps its own anatomy. Only the desk's contact points are shared.
EYE_CENTERS = {"dong": ((155,228),(335,213)), "nailong": ((226,190),(341,201)), "usagi": ((223,282),(321,282))}[CHARACTER]
SHOULDERS = {"dong": ((182,402),(399,413)), "nailong": ((185,367),(398,367)), "usagi": ((163,382),(397,382))}[CHARACTER]
CHARACTER_INK = {"dong":"#231815", "nailong":"#d9a333", "usagi":"#493027"}[CHARACTER]
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)
MOTION = {
    "think": (2,-2,4,-4,-3), "type": (3,6,5,-8,8),
    "read": (4,5,7,5,10), "reference": (-5,9,-2,-4,-10),
    "meeting": (5,0,8,3,-7), "sleep": (-6,-3,12,3,0),
    "return": (-6,3,-6,-5,3), "bump": (-4,4,-5,-18,2),
    "recoil": (-8,-9,-6,-5,-8)
}

def element(parent, tag, **attributes):
    return ET.SubElement(parent, f"{{{NS}}}{tag}", attributes)

def dog(family="", level=0):
    root=ET.parse(ART/("多栋.svg" if CHARACTER == "dong" else f"Characters/{CHARACTER}.svg")).getroot()
    shape=root.find("{*}g")
    parts={n.get("id"):n for n in root.iter() if n.get("id")}
    if CHARACTER != "dong":
        # The raised paw replaces the resting right arm, including at idle.
        shape_body(parts["body"], False, True)
    tilt,x,y,arm,gaze=(v*level for v in MOTION.get(family,(0,0,0,0,0)))
    for name in ("head","near-ear","back-ear"):
        parts[name].set("transform", f"translate({x} {y}) rotate({tilt} 294 335)")
    parts["tail"].set("transform",f"rotate({arm} 414 476)")
    for eye in ("left-pupil","right-pupil"):
        parts[eye].set("transform",f"translate({gaze} 0)")
    if family in ("sip","sleep"):
        parts["head"].remove(parts["open-eyes"])
        element(parts["head"],"path",fill="none",d=CLOSED_EYES,
                **({"stroke":"#765b2f","stroke-width":"5"} if CHARACTER=="nailong" else {}))
    if family not in ("","think","read","meeting","sleep","reference","return","recoil"):
        shape.remove(parts["signature-paw"])
        if family not in ("reach","sip"):
            paw=element(shape,"g",transform=f"rotate({arm} 408 401)")
            if CHARACTER == "usagi":
                element(paw,"path",fill=PAW_COLOR,d="M397 374 Q418 376 433 361 L451 346 Q465 334 471 345 Q476 355 465 365 L446 385 Q422 409 397 400")
            elif CHARACTER == "nailong":
                element(paw,"path",fill=PAW_COLOR,d="M397 365 Q420 363 444 347 L462 333 Q479 323 485 338 Q490 351 477 360 L449 382 Q423 402 399 393")
                element(paw,"path",fill="#97734e",stroke="none",d="M470 330 q5 -10 10 -3 l-2 10Z M481 339 q10 -4 9 5 l-8 4Z")
            else:
                element(paw,"path",fill=PAW_COLOR,d="M401 375 Q423 369 450 357 L479 342 Q498 333 511 341 Q522 347 523 359 Q532 372 517 383 Q502 390 487 385 L448 412 Q422 432 402 412")
                element(paw,"path",fill="none",d="M504 352 Q515 351 521 359",**{"stroke-width":"6"})
    elif family=="recoil":
        parts["signature-paw"].set("transform","rotate(-7 415 395)")
    return root

def bitmap(root, size):
    svg=ET.tostring(root)
    native=NSImage.alloc().initWithData_(NSData.dataWithBytes_length_(svg,len(svg)))
    if not native: raise ValueError("Invalid SVG")
    with Image.open(BytesIO(bytes(native.TIFFRepresentation()))) as raster:
        return raster.convert("RGBA").resize(size, Image.Resampling.LANCZOS)

def shape_body(body, left, right):
    if CHARACTER != "dong":
        for side, remove in (("left", left), ("right", right)):
            part=body.find(f".//*[@id='body-{side}-arm']")
            if remove and part is not None: body.remove(part)
        return
    path = body[0]
    contour = path.get("d")
    if left:
        contour = contour.replace("C155 352 132 361 119 388 C103 423 113 451 149 455 Q165 457 178 455", "Q179 376 178 455")
        body.remove(body[-1])
    if right:
        contour = contour.replace("C442 412 464 398 464 373 C464 354 457 338 440 326", "Q415 361 405 330")
    path.set("d", contour)


def keycaps(parent):
    rows = [
        (["esc", *"1234567890", "−", "⌫"], [1.25]+[1]*11+[1.75]),
        (["tab", *"QWERTYUIOP", "[", "]"], [1.5]+[1]*11+[1.5]),
        (["⇪", *"ASDFGHJKL", ";", "↵"], [1.75]+[1]*10+[2.25]),
        (["⇧", *"ZXCVBNM", ",", ".", "↑", "⇧"], [2]+[1]*10+[2]),
        (["fn", "⌃", "⌥", "⌘", "", "⌘", "←", "↓", "→"], [1,1,1,1.3,4.8,1.3,1,1,1]),
    ]
    for row, (legends, units) in enumerate(rows):
        y = 746 + row*22
        left = 271-row*6.5
        right = 793+row*5.8
        unit = (right-left)/sum(units)
        for legend, span in zip(legends, units):
            w = unit*span-3.0
            color = "#fffdf8"
            if legend in ("esc", "↵"):
                color = "#ffdc8e"
            elif legend in ("⌫", "←", "↓", "→", "↑"):
                color = "#c1e1e4"
            element(parent, "rect", x=f"{left:.1f}", y=str(y), width=f"{w:.1f}", height="20",
                    rx="4", fill=color, stroke="#827d7e", **{"stroke-width":"2.2"})
            if legend:
                cap = element(parent, "text", x=f"{left+w/2:.1f}", y=str(y+13),
                              fill="#5e595a", stroke="none", **{"font-family":"Helvetica",
                              "font-size":"10" if len(legend)==1 else "8", "font-weight":"bold", "text-anchor":"middle"})
                cap.text = legend
            if legend in ("F","J"):
                element(parent, "path", d=f"M{left+w/2-3:.1f} {y+16}h6", stroke="#a29585", **{"stroke-width":"2"})
            left += unit*span


@lru_cache(maxsize=1)
def workstation():
    root = ET.parse(ART/"多栋的双屏工位.svg").getroot()
    keycaps(root.find(".//*[@id='keycaps']"))
    return bitmap(root, (960,720))


def typing_paws(shape, level):
    # The back edge of the keyboard is at 525 in character space.
    shoulders=SHOULDERS
    heights=(530+41*level,571-41*level)
    if CHARACTER != "dong":
        # Lean the whole character toward the keys instead of stretching limbs.
        offset, anchor, squash=(90,308,.5) if CHARACTER=="nailong" else (70,336,.6)
        shoulders=tuple((x,anchor+offset+(y-anchor)*squash) for x,y in SHOULDERS)
        heights=(533+12*level,545-12*level)
    for (x, shoulder), target, y in zip(shoulders, (213,373), heights):
        dx = target-x
        paw = element(shape, "g", transform=f"translate({x} 0)")
        reach = dx
        element(paw, "path", fill=PAW_COLOR, d=(
            f"M-15 {shoulder} Q-21 {shoulder+35} {reach-22} {y-17} Q{reach-21} {y+1} {reach-11} {y+6} "
            f"Q{reach+1} {y+16} {reach+12} {y+8} Q{reach+25} {y+8} {reach+25} {y-8} "
            f"Q{reach+23} {y-30} 14 {shoulder+11}"))
        if CHARACTER == "nailong":
            for offset in (-6,9):
                element(paw,"ellipse",cx=str(reach+offset),cy=str(y+9),rx="4",ry="5",fill="#97734e",stroke="none")
        elif CHARACTER == "dong":
            element(paw, "path", fill="none", d=f"M{reach+8} {y-4} q5 3 4 11", **{"stroke-width":"5"})


def scene(name, family="", level=0):
    # Put a narrow sticker rim around the dog so dark desktops retain its silhouette.
    char = dog(family, level)
    char.set("width","1280")
    char.set("height","960")
    char.set("viewBox","0 0 1280 960")
    shape = char.find("{*}g")
    if family == "type":
        shape.remove(shape[-1])  # the generic raised right paw
        shape_body(shape.find(".//*[@id='body']"), True, True)
        if CHARACTER != "dong":
            offset, anchor, squash=(90,308,.5) if CHARACTER=="nailong" else (70,336,.6)
            for part in ("head","near-ear","back-ear"):
                node=shape.find(f".//*[@id='{part}']")
                node.set("transform",f"translate(0 {offset}) "+node.get("transform", ""))
            body_transform=f"translate(0 {anchor+offset-anchor*squash}) scale(1 {squash})"
            shape.find(".//*[@id='body']").set("transform",body_transform)
            shape.find(".//*[@id='tail']").set("transform",body_transform)
        typing_paws(shape, level)
    elif family in ("reach","sip"):
        shape_body(shape.find(".//*[@id='body']"), False, True)
    transform = "translate(165 99) scale(1.2)"
    if family == "sleep":
        squash = .76-.04*level
        transform += f" translate(0 {535*(1-squash)}) scale(1 {squash})"
    shape.set("transform", transform)
    character = bitmap(char, (960,720))
    shadow = Image.new("RGBA", character.size, "#fffdf7")
    shadow.putalpha(character.getchannel("A").filter(ImageFilter.MaxFilter(9)))
    frame = workstation().copy()
    frame.alpha_composite(shadow)
    frame.alpha_composite(character)
    frame.save(OUT/"DeskArt"/(name+".png"))


def key_layer(name, ids, family="", outline=True):
    char=dog(family)
    g=char.find("{*}g")
    for n in list(g):
        if n.get("id") not in ids: g.remove(n)
    if name.startswith("body-"):
        body=g.find(".//*[@id='body']")
        shape_body(body, name in ("body-left","body-both"), name in ("body-right","body-both"))
    if name == "head":
        eyes = g.find(".//*[@id='open-eyes']")
        for layer in list(eyes):
            if layer.get("clip-path"):
                eyes.remove(layer)
    im=bitmap(char,(560,560))
    im.save(OUT/"DongArt"/(name+".png"))
    if outline:
        alpha=im.getchannel("A")
        rim=Image.new("RGBA",im.size,"white")
        rim.putalpha(alpha.filter(ImageFilter.MaxFilter(13)))
        rim.save(OUT/"DongArt"/(name+"-outline.png"))

def main():
    for folder in ("DongArt","DeskArt"): (OUT/folder).mkdir(parents=True,exist_ok=True)
    for name in ("neutral","reach","sip","recoil"):
        scene(name,"" if name=="neutral" else name,1)
    for family in MOTION:
        if family=="recoil": continue
        for i in range(0 if family=="sleep" else 1,5):
            with objc.autorelease_pool(): scene(f"{family}-{i}",family,i/4)
    if CHARACTER != "dong": return
    for body in ("body","body-left","body-right","body-both"):
        key_layer(body,{"body"})
    key_layer("tail",{"tail"})
    key_layer("ears",{"back-ear","near-ear"})
    key_layer("head",{"head"})
    key_layer("sleep",{"head"},"sleep",False)
    key_layer("paw",{"signature-paw"})
    key_layer("portrait",{"body","tail","back-ear","near-ear","head","signature-paw"},outline=False)

if __name__=="__main__":
    main()
