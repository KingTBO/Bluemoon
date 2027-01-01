# 冬至 as layers, coloured by the time of day. Sky stops are Today's own (mobile/lib/ui/sky.dart, _stops).
T={
 'night':  dict(sky=['#181C1D','#181C1D','#1E2125'], disc=('#FFF8DC','#F5D07E'), crater='#E7BF6C', halo=('#FFE9A8',.42,170), far=('#3B4FB4','#2B3A94'), farsnow=('#DCE4FF',.85), mid=('#222F86','#18226A'), midsnow=('#9FB0EE',.85), snow=('#EEF2FF','#C4CFF2'), shade=('#7084D8',.75), shade2=('#98A8EA',.7), ink='#0B0B1E', house='#0E1444', win='#FFB648', glow=.16, pine='#0C123E', stars=1, flake=.95),
 'dusk':   dict(sky=['#181C1D','#4F4064','#986254'], disc=('#FFE3A6','#FF9E52'), crater=None, halo=('#FFB56B',.5,230), far=('#6A5A92','#54467C'), farsnow=('#F2D9DA',.8), mid=('#3A3166','#2A2350'), midsnow=('#B7A4CC',.8), snow=('#F1E2E4','#C9B4CC'), shade=('#8A76B0',.7), shade2=('#A994C2',.65), ink='#120E28', house='#1A1440', win='#FFB648', glow=.18, pine='#161036', stars=1, flake=.9),
 'sunrise':dict(sky=['#9DB4D8','#CCB2A5','#F3B07C'], disc=('#FFF1C4','#FFB95E'), crater=None, halo=('#FFE2A8',.7,240), far=('#A9A6D6','#8F8CC6'), farsnow=('#FFF6EE',.95), mid=('#7472B4','#5C5AA0'), midsnow=('#E3D8EE',.9), snow=('#FFFAF4','#F3E2E2'), shade=('#B7B0E0',.7), shade2=('#CFC6EA',.7), ink='#1A1638', house='#2A2660', win='#FFC772', glow=.10, pine='#221E52', stars=0, flake=1),
 'day':    dict(sky=['#5084B0','#92ABC4','#9BB1C7'], disc=('#FFFDF0','#FFE9A6'), crater=None, halo=('#FFF6D8',.75,250), far=('#86A6CC','#6F93BE'), farsnow=('#FFFFFF',.95), mid=('#4F77A8','#3E6496'), midsnow=('#DCE9F8',.92), snow=('#FFFFFF','#E6EEF8'), shade=('#9DB6D8',.75), shade2=('#B9CCE6',.7), ink='#14183A', house='#1E2A5C', win='#F6E3B0', glow=0, pine='#16224E', stars=0, flake=1),
}
def svg(t):
    p=T[t]; s=p['sky']
    cr=f'<g fill="{p["crater"]}" opacity=".42"><circle cx="196" cy="160" r="20"/><circle cx="262" cy="226" r="27"/><circle cx="214" cy="252" r="11"/><circle cx="282" cy="150" r="10"/><circle cx="176" cy="214" r="8"/></g>' if p['crater'] else ''
    st='<g fill="#fff"><circle cx="34" cy="52" r="1"/><circle cx="96" cy="150" r=".8"/><circle cx="64" cy="238" r="1.1"/><circle cx="24" cy="300" r=".7"/><circle cx="130" cy="60" r=".7"/><circle cx="368" cy="300" r=".9"/><circle cx="112" cy="290" r=".7"/><circle cx="348" cy="36" r=".7"/><circle cx="70" cy="20" r=".8"/><circle cx="150" cy="200" r=".7"/></g>' if p['stars'] else ''
    hc,ho,hr=p['halo']
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 393 490" width="393" height="490">
<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{s[0]}"/><stop offset=".55" stop-color="{s[1]}"/><stop offset="1" stop-color="{s[2]}"/></linearGradient>
  <radialGradient id="halo" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="{hc}" stop-opacity="{ho}"/><stop offset=".5" stop-color="{hc}" stop-opacity="{ho*.3:.2f}"/><stop offset="1" stop-color="{hc}" stop-opacity="0"/></radialGradient>
  <linearGradient id="moon" x1=".2" y1="0" x2=".8" y2="1"><stop offset="0" stop-color="{p['disc'][0]}"/><stop offset="1" stop-color="{p['disc'][1]}"/></linearGradient>
  <linearGradient id="far" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['far'][0]}"/><stop offset="1" stop-color="{p['far'][1]}"/></linearGradient>
  <linearGradient id="mid" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['mid'][0]}"/><stop offset="1" stop-color="{p['mid'][1]}"/></linearGradient>
  <linearGradient id="snow" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['snow'][0]}"/><stop offset="1" stop-color="{p['snow'][1]}"/></linearGradient>
  <filter id="rough" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="3" seed="4"/><feDisplacementMap in="SourceGraphic" scale="5"/></filter>
  <filter id="rough2" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".09" numOctaves="2" seed="9"/><feDisplacementMap in="SourceGraphic" scale="2.4"/></filter>
  <g id="bl"><g fill="#E9472D"><circle cx="0" cy="-4.6" r="4"/><circle cx="4.4" cy="-1.4" r="4"/><circle cx="2.7" cy="3.7" r="4"/><circle cx="-2.7" cy="3.7" r="4"/><circle cx="-4.4" cy="-1.4" r="4"/></g><g fill="#C2321F" opacity=".55"><circle cx="2.7" cy="3.7" r="3"/><circle cx="-2.7" cy="3.7" r="3"/></g><circle r="2.1" fill="#FFD36B"/></g>
  <g id="bud"><circle r="2.8" fill="#E9472D"/></g>
</defs>
<rect width="393" height="490" fill="url(#sky)"/>
<g transform="translate(0 30)">
{st}
<circle cx="238" cy="196" r="{hr}" fill="url(#halo)"/>
<g filter="url(#rough2)"><circle cx="238" cy="196" r="104" fill="url(#moon)"/>{cr}</g>
<g filter="url(#rough)">
<path d="M-10 352 L44 300 L80 326 L128 282 L170 322 L214 298 L262 340 L312 304 L360 342 L403 322 L403 470 L-10 470Z" fill="url(#far)"/>
<path d="M128 282 L170 322 L146 322 L124 300Z M44 300 L80 326 L60 326 L42 314Z M312 304 L360 342 L338 340 L310 320Z M214 298 L240 322 L222 322Z" fill="{p['farsnow'][0]}" opacity="{p['farsnow'][1]}"/>
<path d="M-10 392 L52 342 L96 370 L150 326 L206 376 L250 352 L300 392 L352 358 L403 390 L403 470 L-10 470Z" fill="url(#mid)"/>
<path d="M150 326 L206 376 L172 370 L146 346Z M52 342 L96 370 L70 368 L50 354Z M352 358 L403 390 L372 386 L350 370Z" fill="{p['midsnow'][0]}" opacity="{p['midsnow'][1]}"/>
<path d="M-10 420 C60 388 120 398 180 408 C250 420 300 392 403 404 L403 470 L-10 470Z" fill="url(#snow)"/>
<path d="M66 410 L20 470 L-10 470 L-10 446 L52 408Z" fill="{p['shade'][0]}" opacity="{p['shade'][1]}"/>
<path d="M306 416 L262 470 L224 470 L292 414Z M336 420 L312 470 L290 470 L328 418Z" fill="{p['shade'][0]}" opacity="{p['shade'][1]}"/>
<path d="M403 404 C360 400 330 404 300 412 L403 450Z" fill="{p['shade2'][0]}" opacity="{p['shade2'][1]}"/>
</g>
<g transform="translate(60 386)">
  <circle cx="18" cy="16" r="30" fill="#FFB648" opacity="{p['glow']}"/>
  <path d="M-4 26 L-4 10 L20 -6 L44 10 L44 26Z" fill="{p['house']}"/>
  <path d="M-11 13 L20 -11 L51 13 L44 15 L20 -3 L-4 15Z" fill="#fff"/>
  <rect x="11" y="9" width="13" height="13" rx="1.5" fill="{p['win']}"/><path d="M17.5 9V22M11 15.5H24" stroke="{p['house']}" stroke-width="1.3"/>
  <rect x="30" y="12" width="7" height="14" fill="#E9472D"/>
</g>
<g fill="{p['pine']}"><path d="M300 416 L313 376 L326 416Z"/><path d="M303 402 L313 364 L323 402Z"/><path d="M330 420 L339 394 L348 420Z"/></g>
<g fill="#fff"><path d="M307 386 L313 364 L319 386 L313 380Z"/><path d="M335 406 L339 394 L343 406 L339 403Z"/></g>
<g filter="url(#rough2)" fill="none" stroke-linecap="round" stroke-linejoin="round">
  <path d="M410 64 C356 86 330 128 290 142 C252 155 214 138 170 160" stroke="{p['ink']}" stroke-width="15"/>
  <path d="M332 122 C330 168 306 196 278 214 C262 224 254 242 250 262" stroke="{p['ink']}" stroke-width="9"/>
  <path d="M292 142 C280 112 262 92 238 78" stroke="{p['ink']}" stroke-width="7"/>
  <path d="M214 146 C196 132 184 116 176 96" stroke="{p['ink']}" stroke-width="5"/>
  <path d="M296 202 C314 214 334 218 356 214" stroke="{p['ink']}" stroke-width="5"/>
  <path d="M366 84 C360 60 346 42 326 28" stroke="{p['ink']}" stroke-width="7"/>
  <path d="M252 86 C242 70 240 56 244 40" stroke="{p['ink']}" stroke-width="4"/>
  <path d="M404 57 C352 78 328 120 290 133 C254 145 216 129 174 150" stroke="#fff" stroke-width="5.5"/>
  <path d="M327 130 C324 166 302 190 276 207" stroke="#fff" stroke-width="3.2"/>
  <path d="M289 133 C277 108 260 90 240 78" stroke="#fff" stroke-width="2.8"/>
  <path d="M362 80 C356 60 344 44 328 31" stroke="#fff" stroke-width="2.8"/>
</g>
<use href="#bl" x="238" y="76" transform="rotate(10 238 76)"/><use href="#bl" x="176" y="94" transform="rotate(20 176 94)"/><use href="#bl" x="250" y="264" transform="rotate(-14 250 264)"/><use href="#bl" x="358" y="214"/><use href="#bl" x="312" y="176" transform="rotate(30 312 176)"/><use href="#bl" x="326" y="27"/><use href="#bl" x="196" y="160" transform="rotate(8 196 160)"/><use href="#bl" x="366" y="110" transform="rotate(40 366 110)"/><use href="#bl" x="244" y="38" transform="rotate(25 244 38)"/><use href="#bl" x="268" y="150" transform="rotate(50 268 150)"/>
<use href="#bud" x="262" y="100"/><use href="#bud" x="280" y="222"/><use href="#bud" x="330" y="206"/><use href="#bud" x="226" y="132"/><use href="#bud" x="306" y="150"/><use href="#bud" x="386" y="64"/><use href="#bud" x="346" y="52"/><use href="#bud" x="186" y="118"/>
<g fill="#fff" opacity="{p['flake']}"><circle cx="30" cy="330" r="2.2"/><circle cx="90" cy="200" r="1.8"/><circle cx="140" cy="240" r="2"/><circle cx="376" cy="262" r="2.4"/><circle cx="60" cy="110" r="1.6"/><circle cx="380" cy="340" r="1.8"/><circle cx="20" cy="170" r="1.5"/><circle cx="120" cy="120" r="1.4"/><circle cx="150" cy="330" r="1.8"/><circle cx="210" cy="340" r="1.6"/><circle cx="100" cy="30" r="1.6"/></g>
</g></svg>'''
def real(t):
    import kit,re
    x=svg(t)
    x=re.sub(r'  <radialGradient id="halo" cx="\.5".*?</radialGradient>\n','',x,flags=re.S)
    a=x.index('<circle cx="238" cy="196" r="'); b=x.index('\n',x.index('<g filter="url(#rough2)"><circle cx="238" cy="196" r="104"'))
    return x[:a]+kit.disc_real(t)+x[b:]
if __name__=='__main__':
    import kit
    if kit.REAL:
        for t in T: open(f'{kit.OUT}/dongzhi-{t}.svg','w').write(real(t))
    else:
        for t in T: open(f'art2/dongzhi-{t}.svg','w').write(svg(t))
    print('ok')
