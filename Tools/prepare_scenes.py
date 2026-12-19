"""Small, transparent meme scenes, using the existing layered 多栋 character.

References: qiubiaoqing's beagle chair/pillow collection and Sohu's 多栋
reaction collection. All frames below are assembled from our local SVG rig.
"""
import math
from pathlib import Path
from xml.etree import ElementTree as ET
from PIL import Image, ImageFilter
import objc
from prepare_art import dog, bitmap, element, shape_body, workstation, OUT, ART, CHARACTER, PAW_COLOR, EYE_CENTERS, CHARACTER_INK

INK = '#231815'
WHITE = '#fffdf8'
BLUE = '#a9dce5'

def group(root, **attrs):
    return element(root, 'g', **dict({'stroke':INK,'stroke-width':'10.5',
        'stroke-linecap':'round', 'stroke-linejoin':'round'}, **attrs))

def path(root, d, fill='none', **attrs):
    return element(root, 'path', d=d, fill=fill, **attrs)

def oval(root, x, y, rx, ry, fill, **attrs):
    return element(root, 'ellipse', cx=str(x), cy=str(y), rx=str(rx), ry=str(ry), fill=fill, **attrs)

def rect(root, x, y, w, h, r, fill, **attrs):
    return element(root, 'rect', x=str(x), y=str(y), width=str(w), height=str(h), rx=str(r), fill=fill, **attrs)

def rig(root, transform, family='', level=0):
    char = dog(family,level)
    # Preserve the eye/muzzle clipping paths of the approved drawing.
    root.append(char.find('{*}defs'))
    shape = char.find('{*}g')
    root.append(shape)
    shape.set('transform',transform)
    return shape

def clean_arms(shape):
    paw=shape.find(".//*[@id='signature-paw']")
    if paw is not None: shape.remove(paw)
    shape_body(shape.find(".//*[@id='body']"), True, True)

def arm(shape, d):
    # The rabbit has smooth little mittens; the dragon's paws are stubbier.
    if CHARACTER == 'usagi':
        d=d.replace('M177 ', 'M163 ').replace('M176 ', 'M163 ').replace('M179 ', 'M163 ').replace('M414 ', 'M397 ').replace('M415 ', 'M397 ')
    path(shape,d,PAW_COLOR,**({'stroke':CHARACTER_INK,'stroke-width':'2.5'} if CHARACTER=='nailong' else {}))

def glasses(head):
    if CHARACTER != 'dong':
        (lx,ly),(rx,ry)=EYE_CENTERS
        for x,y in EYE_CENTERS:
            lens='#304035' if CHARACTER=='nailong' else CHARACTER_INK
            path(head,f'M{x-34} {y-19} h68 v22 q-4 23 -34 23 q-28 0 -34 -23Z',lens,stroke=lens,**{'stroke-width':'5'})
            path(head,f'M{x-21} {y-10} l16 19',stroke=WHITE,**{'stroke-width':'4'})
        path(head,f'M{lx+34} {ly-7} Q{(lx+rx)/2} {min(ly,ry)-18} {rx-34} {ry-7}',stroke=lens,**{'stroke-width':'5'})
        return
    path(head,'M83 211 Q143 198 226 211 L226 241 Q209 279 160 275 Q108 273 93 245Z',INK)
    path(head,'M265 199 Q326 180 405 175 L403 222 Q386 261 335 260 Q288 261 275 230Z',INK)
    path(head,'M228 220 Q246 209 265 213 M405 183 L429 177')
    path(head,'M116 220 l27 33 M297 207 l26 30','#fff',stroke='#fff',**{'stroke-width':'7'})

def watermelon(root,x,y,size=1,bite=False):
    g=group(root,transform=f'translate({x} {y}) scale({size})')
    path(g,'M-98 -42 L98 -42 Q65 78 0 81 Q-69 76 -98 -42Z','#afd0a2')
    path(g,'M-79 -42 L79 -42 Q49 56 0 58 Q-51 53 -79 -42Z','#ed938b',stroke='none')
    for a,b in [(-42,-5),(0,17),(39,-7)]:
        oval(g,a,b,4,8,INK,stroke='none')
    if bite:
        path(g,'M13 -47 Q12 -20 31 -25 Q36 -5 53 -21 Q75 -14 76 -47',WHITE)
    return g

def build(kind, frame, event=False):
    root=ET.Element('{http://www.w3.org/2000/svg}svg',width='1280',height='960',viewBox='0 0 1280 960')
    t=frame*math.tau/8
    w=math.sin(t)
    c=math.cos(t)
    back=group(root)
    front=None
    if kind=='disco':
        # Soft floor and two little speakers; no strobe or full-window backdrop.
        oval(back,660,838,421,52,'#e9e1ec',stroke='none')
        for x in (150,1000):
            speaker=group(back,transform=f'translate({x} 650) rotate({-3*w if x==150 else 3*w} 58 80)')
            rect(speaker,0,0,120,180,20,'#b6aaa9')
            oval(speaker,60,51,22,22,WHITE)
            oval(speaker,60,122,38,38,INK)
            oval(speaker,60,122,20+3*c,20+3*c,'#d6c5dd',stroke='none')
        path(back,'M640 64 V111',stroke='#827477',**{'stroke-width':'7'})
        oval(back,640,164,53,53,'#d7e2dd')
        path(back,'M588 159 h104 M600 183 h80 M609 125 v77 M640 113 v104 M670 125 v77',stroke='#82948b',**{'stroke-width':'5'})
        shape=rig(root,f'translate({307+14*w} {185-18*abs(w)}) scale(1.3) rotate({7*w} 294 430)')
        clean_arms(shape)
        glasses(shape.find(".//*[@id='head']"))
        arm(shape,'M177 377 Q145 359 126 334 L108 293 Q95 271 80 281 Q63 292 76 311 L94 355 Q122 418 178 419')
        arm(shape,'M414 375 Q443 362 465 341 L491 297 Q505 279 518 291 Q531 302 517 321 L495 366 Q464 416 414 418')
        for x,y in [(226,395),(1041,403)]:
            n=group(root,transform=f'translate({x} {y+18*w})',stroke='#9076a2')
            path(n,'M0 52 V0 L40 -8 V40')
            oval(n,-12,52,15,10,'#9076a2',stroke='none')
            oval(n,28,40,15,10,'#9076a2',stroke='none')
    elif kind=='swim':
        oval(back,651,815,417,63,'#d9f0f1',stroke='none')
        oval(back,651,701,331,112,'#e4b2ba')
        oval(back,651,688,197,68,'#6e7370')
        shape=rig(root,f'translate({306+9*w} {165+9*c}) scale(1.25)')
        # Lower half disappears inside the ring, rather than standing on water.
        shape.remove(shape.find(".//*[@id='body']"))
        shape.remove(shape.find(".//*[@id='tail']"))
        shape.remove(shape.find(".//*[@id='signature-paw']"))
        body=ET.Element('{http://www.w3.org/2000/svg}g')
        if CHARACTER=='usagi':
            path(body,'M164 340 Q150 397 177 432 Q274 466 395 424 L397 340Z',PAW_COLOR,stroke=CHARACTER_INK,**{'stroke-width':'8'})
        elif CHARACTER=='nailong':
            path(body,'M189 319 C171 352 168 391 182 425 Q290 453 399 418 C411 387 411 350 388 319Z',PAW_COLOR)
            path(body,'M290 338 C252 338 223 365 223 401 Q222 440 290 440 Q357 440 357 401 C357 365 328 338 290 338Z','url(#nailong-belly)',stroke='none')
        else:
            path(body,'M176 336 Q165 388 180 432 Q286 461 405 416 L407 332Z',PAW_COLOR)
        shape.insert(0,body)
        front=group(root)
        path(front,'M320 691 Q343 805 651 816 Q958 815 982 691 Q934 722 854 728 Q675 791 456 728 Q371 721 320 691Z','#efbec3')
        path(front,'M358 741 Q413 780 478 782 M844 782 Q919 775 943 746',stroke=WHITE,**{'stroke-width':'20'})
        for x,sign in [(424,-1),(855,1)]:
            g=group(front,transform=f'translate({x} {733+14*w*sign}) rotate({10*w*sign})')
            if CHARACTER=='nailong':
                path(g,'M-33 -26 Q-50 -21 -42 8 L-31 39 Q-22 58 2 51 Q25 48 25 28 L28 1 Q27 -25 6 -28Z',PAW_COLOR,stroke=CHARACTER_INK,**{'stroke-width':'3'})
                for a,b in [(-25,43),(-9,49),(8,46)]:oval(g,a,b,5,6,'#97734e',stroke='none')
            else:
                path(g,'M-40 -32 Q-62 -26 -53 10 L-38 60 Q-35 77 -20 73 Q-9 90 7 78 Q29 82 32 63 L36 0 Q33 -27 11 -35Z',PAW_COLOR)
                path(g,'M-16 62 v15 M8 60 v17',**{'stroke-width':'6'})
        path(front,f'M315 {843+6*c} q68 25 117 0 M848 {851-6*c} q71 23 125 -3',stroke='#7bb8c4',**{'stroke-width':'8'})
        if event:
            for x,y in [(286,636),(991,652),(326,552),(1020,581)]:
                path(front,f'M{x} {y+22*c} q-22 -36 0 -53 q25 23 0 53Z',BLUE,stroke='#609aa7',**{'stroke-width':'7'})
        else:
            fish=group(front,transform=f'translate({1073-19*w} 823)')
            path(fish,'M-44 0 Q-12 -31 15 -4 L38 -22 L38 20 L15 7 Q-16 32 -44 0Z','#f1ca82',**{'stroke-width':'7'})
            oval(fish,-25,-2,3,3,INK,stroke='none')
    elif kind in ('slack','meltdown'):
        shape=rig(root,'translate(165 99) scale(1.2)','reference',.5*w)
        clean_arms(shape)
        if kind=='slack':
            arm(shape,'M176 382 Q170 415 201 444 L241 459 Q261 458 258 440 L217 412 L205 386')
            arm(shape,'M415 376 Q435 409 405 441 L365 459 Q345 456 347 438 L384 409 L387 381')
            phone=group(shape,transform=f'rotate({-7+3*w} 300 422)')
            rect(phone,250,343,105,159,18,INK)
            rect(phone,262,365,81,109,7,'#a9ced0',stroke='none')
            rect(phone,284,351,37,5,2,'#c6c6bd',stroke='none')
            rect(phone,274,380,53,36,7,'#ffdfaa',stroke='none')
            path(phone,f'M276 {430+5*c} h49 m-49 17 h33',stroke=WHITE,**{'stroke-width':'8'})
        else:
            head=shape.find(".//*[@id='head']")
            head.remove(head.find(".//*[@id='open-eyes']"))
            if CHARACTER != 'dong':
                for x,y in EYE_CENTERS:
                    path(head,f'M{x-18} {y-8} l36 16',**{'stroke-width':'7'})
                    path(head,f'M{x} {y+13} q-7 30 0 49',stroke=BLUE,**{'stroke-width':'14'})
                mouth=head.find(".//*[@id='mouth']")
                if mouth is not None:head.remove(mouth)
                mx,my=(291,267) if CHARACTER=='nailong' else (274,332)
                oval(head,mx,my,15,18,'#56382c' if CHARACTER=='nailong' else CHARACTER_INK,stroke='none')
            else:
                path(head,'M103 213 L207 235 M276 219 L390 187')
            if CHARACTER=='dong': path(head,'M145 236 Q135 281 153 351 M329 236 Q336 292 323 332',stroke=BLUE,**{'stroke-width':'24'})
            if CHARACTER=='dong': path(head,'M174 346 Q209 317 266 332 L272 369 Q204 354 174 365Z','#eaada1')
            arm(shape,'M179 380 Q171 364 143 349 L116 317 Q95 302 87 315 Q73 332 93 348 L117 381 Q144 414 178 416')
            arm(shape,'M415 376 Q451 403 442 439 Q438 461 422 460 Q403 458 406 437 L386 402')
            for x,y in [(795,218),(857,139)]:
                path(back,f'M{x} {y+15*w} q-32 -21 -8 -50 q24 -26 -3 -43',stroke='#c5b8ad',**{'stroke-width':'11'})
    elif kind=='lounge':
        # Armchair pose: head rig stays recognisable, torso and legs recline.
        rect(back,345,224,550,514,92,'#b5c7c2')
        rect(back,310,619,630,170,71,'#cad8ce')
        path(back,'M618 777 v93 M468 890 L618 862 L800 892',stroke='#675b57',**{'stroke-width':'24'})
        shape=rig(root,f'translate(291 {167+4*w}) scale(1.2) rotate(-9 294 340)')
        clean_arms(shape)
        body=shape.find(".//*[@id='body']")
        for n in list(body):body.remove(n)
        if CHARACTER=='usagi':
            path(body,'M165 336 Q138 390 167 439 Q201 484 270 490 Q349 490 391 444 Q415 402 397 337Z',PAW_COLOR)
            path(body,'M243 481 l5 30 q6 17 15 7 l3 -20 q4 -9 6 2 l1 17 q8 15 16 4 l-2 -35',PAW_COLOR,**{'stroke-width':'8'})
        elif CHARACTER=='nailong':
            path(body,'M213 309 C190 315 178 345 175 375 C162 418 186 465 237 486 C306 511 381 487 401 451 C419 415 413 358 384 319 C349 296 251 299 213 309Z',PAW_COLOR)
            oval(body,293,410,77,77,'url(#nailong-belly)',stroke='none')
            path(body,'M213 467 Q193 483 210 505 L229 524 Q247 532 262 517 L270 490Z',PAW_COLOR)
            for x,y in [(230,523),(243,522),(255,517)]:oval(body,x,y,5,5,'#97734e',stroke='none')
        else:
            path(body,'M177 334 Q136 375 167 431 Q190 504 294 507 L398 465 Q463 445 444 377 L415 327Z',PAW_COLOR)
            path(body,'M244 450 Q222 459 231 484 L250 514 Q245 543 264 545 Q291 546 291 522 L293 479Z',PAW_COLOR)
        arm(shape,'M193 373 Q164 380 145 401 L128 416 Q116 427 127 439 Q138 450 151 440 L177 423 Q189 415 199 403Z' if CHARACTER=='nailong' else 'M176 377 Q138 391 115 414 Q95 421 105 442 Q119 456 134 446 L181 423')
        arm(shape,'M389 365 Q411 367 428 385 L449 407 Q465 418 457 433 Q447 446 434 432 L411 417 Q394 407 389 389Z' if CHARACTER=='nailong' else 'M415 378 Q451 390 456 416 L465 438 Q478 449 490 437 Q501 425 481 401 L452 367')
        front=group(root)
        rect(front,287,655,134,90,34,'#b5c7c2')
        glass=group(front,transform=f'translate(903 {671-4*w})')
        path(glass,'M-50 -80 L50 -80 Q47 -6 0 0 Q-47 -6 -50 -80Z',WHITE)
        path(glass,'M-43 -43 L43 -43 Q33 -5 0 -4 Q-33 -5 -43 -43Z','#c58783',stroke='none')
        path(glass,'M0 0 v78 M-42 82 h84',**{'stroke-width':'9'})
    elif kind=='fight':
        # One indignant pet swings its little bone, with a readable wind-up.
        oval(back,655,852,364,38,'#e8dfce',stroke='none')
        swing=(0.,-.3,-.7,.6,1.,.3,-.1,0.)[frame]
        shape=rig(root,f'translate({287+8*swing} {163-10*abs(swing)}) scale(1.25) rotate({-5*swing} 294 430)')
        clean_arms(shape)
        head=shape.find(".//*[@id='head']")
        for x,y in EYE_CENTERS:
            path(head,f'M{x-25} {y-34} l42 13',stroke=CHARACTER_INK,**{'stroke-width':'8'})
        # Free paw curls into a determined little fist.
        arm(shape,'M177 378 Q143 373 134 350 L129 330 Q116 319 107 332 Q98 324 88 338 Q79 346 90 360 L105 385 Q130 416 178 417')
        sy=367 if CHARACTER=='nailong' else 382 if CHARACTER=='usagi' else 402
        weapon=group(shape,transform=f'rotate({-20+55*swing} 399 {sy})',stroke=CHARACTER_INK,**{'stroke-width':'3' if CHARACTER=='nailong' else '8'})
        path(weapon,f'M397 {sy-14} Q434 {sy-27} 461 {sy-50} Q475 {sy-67} 487 {sy-53} Q502 {sy-53} 499 {sy-36} Q499 {sy-20} 483 {sy-20} L449 {sy+7} Q421 {sy+23} 397 {sy+17}',PAW_COLOR)
        bone=group(weapon,transform=f'translate(482 {sy-42}) rotate(34)',stroke=CHARACTER_INK,**{'stroke-width':'8'})
        path(bone,'M-14 21 L-14 -115 Q-51 -117 -45 -145 Q-40 -171 -15 -160 Q-3 -182 17 -165 Q45 -178 53 -151 Q61 -124 20 -115 L20 21 Q54 25 48 50 Q41 73 17 59 Q1 80 -17 62 Q-43 74 -51 49 Q-60 24 -14 21Z','#fffaf0')
        path(bone,'M-6 -115 L-6 -24',stroke='#e3d5bd',**{'stroke-width':'6'})
        # The gripping paw sits over the bone so it reads as held, not floating.
        path(weapon,f'M465 {sy-51} Q480 {sy-65} 491 {sy-51} Q507 {sy-49} 499 {sy-31} Q489 {sy-20} 475 {sy-29} Q460 {sy-32} 465 {sy-51}Z',PAW_COLOR)
        path(weapon,f'M477 {sy-48} l11 4 M475 {sy-38} l10 4',**{'stroke-width':'4'})
        front=group(root)
        if frame in (3,4,5):
            path(front,'M1003 245 Q1111 336 1090 474 M1046 251 Q1152 344 1126 452',stroke='#c5b49b',**{'stroke-width':'10'})
            star=group(front,transform=f'translate({1109-20*swing} {586+14*swing}) rotate({15*swing})',**{'stroke-width':'7'})
            path(star,'M0 -32 L10 -10 L34 -8 L15 8 L20 31 L0 17 L-21 31 L-16 6 L-35 -9 L-10 -11Z','#e8bf70')
        else:
            # A tiny comic anger mark; no second character or dust-cloud opponent.
            path(front,'M1080 267 v22 h-22 M1100 267 v22 h22 M1080 329 v-22 h-22 M1100 329 v-22 h22',stroke='#db8c73',**{'stroke-width':'9'})
        for x,y in [(439,856),(833,855)]:
            path(front,f'M{x} {y} q-14 -23 -28 -4 q-21 -7 -23 14',stroke='#b7a895',**{'stroke-width':'7'})
    elif kind=='snack':
        oval(back,652,825,372,45,'#e8dfce',stroke='none')
        shape=rig(root,f'translate(290 {173+5*w}) scale(1.3)','meeting',.4*w)
        clean_arms(shape)
        arm(shape,'M177 378 Q161 419 200 443 L238 441 Q252 432 241 420 L210 410 L204 380')
        arm(shape,'M414 375 Q423 413 393 435 L361 442 Q340 438 348 424 L382 404 L384 379')
        watermelon(shape,295,433,1.05,event)
        front=group(root)
        watermelon(front,1004,783,.76)
        if event:
            for x,y in [(488,596),(669,559)]:
                path(front,f'M{x} {y+8*c} l9 11 l-15 3Z','#ed938b',stroke='none')
    else:
        raise ValueError(kind)
    return root

def main():
    directory=OUT/'DeskArt'
    directory.mkdir(parents=True,exist_ok=True)
    scene_art=ART/'Scenes' if CHARACTER=='dong' else ART/'Characters'/CHARACTER/'Scenes'
    count=0
    for kind in ('disco','swim','slack','lounge','snack','meltdown','fight'):
        for event in ([False,True] if kind in ('swim','snack') else [False]):
            for frame in range(8):
                with objc.autorelease_pool():
                    root=build(kind,frame,event)
                    scene_art.mkdir(parents=True,exist_ok=True)
                    stem=f'scene-{kind}{"-event" if event else ""}-{frame}'
                    (scene_art/f'{stem}.svg').write_bytes(ET.tostring(root))
                    im=bitmap(root,(960,720))
                    rim=Image.new('RGBA',im.size,WHITE)
                    rim.putalpha(im.getchannel('A').filter(ImageFilter.MaxFilter(9)))
                    if kind in ('slack','meltdown'):
                        canvas=workstation().copy()
                    else:canvas=Image.new('RGBA',im.size)
                    canvas.alpha_composite(rim)
                    canvas.alpha_composite(im)
                    canvas.save(directory/(stem+'.png'))
                    count+=1
    print(f'{count} scene frames prepared for {CHARACTER}')

if __name__=='__main__':main()
