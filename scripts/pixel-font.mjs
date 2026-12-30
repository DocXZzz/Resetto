// Builds a proportional pixel TTF. 1 font pixel = 100 units, em = 10 px (8 up, 2 down).
import fs from 'node:fs';
// rows top to bottom from cap height (row 0) ; rows 7-8 hang below the baseline
const G={
A:'.##. #..# #..# #### #..# #..# #..#',B:'###. #..# #..# ###. #..# #..# ###.',C:'.##. #..# #... #... #... #..# .##.',
D:'###. #..# #..# #..# #..# #..# ###.',E:'#### #... #... ###. #... #... ####',F:'#### #... #... ###. #... #... #...',
G:'.##. #..# #... #.## #..# #..# .###',H:'#..# #..# #..# #### #..# #..# #..#',I:'### .#. .#. .#. .#. .#. ###',
J:'..## ...# ...# ...# ...# #..# .##.',K:'#..# #..# #.#. ##.. #.#. #..# #..#',L:'#... #... #... #... #... #... ####',
M:'#...# ##.## #.#.# #.#.# #...# #...# #...#',N:'#..# ##.# ##.# #.## #.## #..# #..#',O:'.##. #..# #..# #..# #..# #..# .##.',
P:'###. #..# #..# ###. #... #... #...',Q:'.##. #..# #..# #..# #..# #.#. .#.#',R:'###. #..# #..# ###. #.#. #..# #..#',
S:'.### #... #... .##. ...# ...# ###.',T:'##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..',U:'#..# #..# #..# #..# #..# #..# .##.',
V:'#...# #...# #...# #...# .#.#. .#.#. ..#..',W:'#...# #...# #...# #.#.# #.#.# ##.## #...#',X:'#...# #...# .#.#. ..#.. .#.#. #...# #...#',
Y:'#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..',Z:'#### ...# ..#. ..#. .#.. #... ####',
a:'.... .... .##. ...# .### #..# .###',b:'#... #... ###. #..# #..# #..# ###.',c:'... ... .## #.. #.. #.. .##',
d:'...# ...# .### #..# #..# #..# .###',e:'.... .... .##. #..# #### #... .###',f:'..# .#. ### .#. .#. .#. .#.',
g:'.... .... .### #..# #..# #..# .### ...# .##.',h:'#... #... ###. #..# #..# #..# #..#',i:'# . # # # # #',
j:'.# .. .# .# .# .# .# .# #.',k:'#... #... #..# #.#. ##.. #.#. #..#',l:'#. #. #. #. #. #. .#',
m:'..... ..... ####. #.#.# #.#.# #.#.# #.#.#',n:'.... .... ###. #..# #..# #..# #..#',o:'.... .... .##. #..# #..# #..# .##.',
p:'.... .... ###. #..# #..# #..# ###. #... #...',q:'.... .... .### #..# #..# #..# .### ...# ...#',r:'... ... #.# ##. #.. #.. #..',
s:'.... .... .### #... .##. ...# ###.',t:'.#. .#. ### .#. .#. .#. ..#',u:'.... .... #..# #..# #..# #..# .###',
v:'..... ..... #...# #...# .#.#. .#.#. ..#..',w:'..... ..... #.#.# #.#.# #.#.# #.#.# .#.#.',x:'.... .... #..# #..# .##. #..# #..#',
y:'.... .... #..# #..# #..# #..# .### ...# .##.',z:'.... .... #### ..#. .#.. #... ####',
0:'.##. #..# #..# #..# #..# #..# .##.',1:'..#. .##. ..#. ..#. ..#. ..#. .###',2:'.##. #..# ...# ..#. .#.. #... ####',
3:'###. ...# ...# .##. ...# ...# ###.',4:'#..# #..# #..# #### ...# ...# ...#',5:'#### #... ###. ...# ...# #..# .##.',
6:'.##. #... #... ###. #..# #..# .##.',7:'#### ...# ...# ..#. ..#. .#.. .#..',8:'.##. #..# #..# .##. #..# #..# .##.',9:'.##. #..# #..# .### ...# ...# .##.',
'.':'. . . . . . #','…':'..... ..... ..... ..... ..... ..... #.#.#',',':'.. .. .. .. .. .. .# #.',':':'. . # . . # .',';':'.. .. .# .. .. .# #.',
'!':'# # # # # . #','?':'.##. #..# ...# ..#. .#.. .... .#..',"'":'# # . . . . .','’':'.# #. .. .. .. .. ..','‘':'#. .# .. .. .. .. ..','"':'#.# #.# ... ... ... ... ...','“':'#.# #.# ... ... ... ... ...','”':'#.# #.# ... ... ... ... ...',
'-':'... ... ... ### ... ... ...','–':'.... .... .... #### .... .... ....','—':'..... ..... ..... ##### ..... ..... .....','_':'.... .... .... .... .... .... ####',
'+':'... ... .#. ### .#. ... ...','=':'... ... ### ... ### ... ...','/':'..# ..# .#. .#. .#. #.. #..','\\':'#.. #.. .#. .#. .#. ..# ..#',
'(':'.# #. #. #. #. #. .#',')':'#. .# .# .# .# .# #.','[':'## #. #. #. #. #. ##',']':'## .# .# .# .# .# ##','{':'..# .#. .#. #.. .#. .#. ..#','}':'#.. .#. .#. ..# .#. .#. #..',
'<':'... ..# .#. #.. .#. ..# ...','>':'... #.. .#. ..# .#. #.. ...','%':'#...# #..#. ...#. ..#.. .#... .#..# #...#','·':'. . . # . . .','~':'..... ..... .#..# #.#.# #..#. ..... .....',
'&':'.#.. #.#. #.#. .#.. #.## #.#. .#.#','@':'.###. #...# #.### #.#.# #.### #.... .###.','#':'.#.#. .#.#. ##### .#.#. ##### .#.#. .#.#.','*':'... #.# .#. #.# ... ... ...','$':'..#.. .#### #.#.. .###. ..#.# ####. ..#..','|':'# # # # # # # #','`':'#. .# .. .. .. .. ..','^':'.#. #.# ... ... ... ... ...','⌘':'#...# .###. .#.#. .#.#. .###. #...# .....','→':'..... ..#.. ...#. ##### ...#. ..#.. .....','←':'..... ..#.. .#... ##### .#... ..#.. .....'};
// letters whose stems close up when smeared get their own bold shapes
const GB={m:'........ ........ #######. ##.##.## ##.##.## ##.##.## ##.##.##',w:'........ ........ ##.##.## ##.##.## ##.##.## ##.##.## .######.',
M:'##...## ###.### ####### ##.#.## ##...## ##...## ##...##',W:'##...## ##...## ##...## ##.#.## ####### ###.### ##...##',
'…':'........ ........ ........ ........ ........ ........ ##.##.##',
v:'...... ...... ##..## ##..## ##..## .####. ..##..',V:'##..## ##..## ##..## ##..## .####. .####. ..##..',X:'##..## ##..## .####. ..##.. .####. ##..## ##..##',Y:'##..## ##..## .####. ..##.. ..##.. ..##.. ..##..'};
function build(bold){
  const glyphs=[{adv:500,cont:[[[0,0],[0,700],[400,700],[400,0]],[[100,100],[300,100],[300,600],[100,600]]]},{adv:300,cont:[]},{adv:300,cont:[]}];
  const map=[[32,1],[160,2],[0x202F,2]];
  for(const [ch,src] of Object.entries(G)){
    let rows=src.split(' ').map(r=>[...r].map(c=>c==='#')),w=rows[0].length;
    if(bold&&GB[ch]){rows=GB[ch].split(' ').map(r=>[...r].map(c=>c==='#'));w=rows[0].length}else if(bold){w+=1;rows=rows.map(r=>Array.from({length:w},(_,i)=>!!(r[i]||r[i-1])))}
    const on=(x,y)=>!!rows[y]?.[x],E=new Map(),key=(x,y)=>x+','+y,add=(a,b)=>{const k=key(...a);(E.get(k)||E.set(k,[]).get(k)).push(b)};
    rows.forEach((r,y)=>r.forEach((v,x)=>{if(!v)return;const t=7-y,b=t-1;
      if(!on(x,y-1))add([x,t],[x+1,t]);if(!on(x+1,y))add([x+1,t],[x+1,b]);if(!on(x,y+1))add([x+1,b],[x,b]);if(!on(x-1,y))add([x,b],[x,t])}));
    const cont=[];
    while(E.size){const k0=E.keys().next().value,s=k0.split(',').map(Number);let p=s,d=null;const pts=[];
      do{const l=E.get(key(...p));let i=0;if(l.length>1&&d){ // keep diagonal neighbours apart: turn right
          i=l.findIndex(q=>{const e=[q[0]-p[0],q[1]-p[1]];return d[0]*e[1]-d[1]*e[0]<0});if(i<0)i=0}
        const q=l.splice(i,1)[0];if(!l.length)E.delete(key(...p));const e=[q[0]-p[0],q[1]-p[1]];
        if(!d||e[0]!==d[0]||e[1]!==d[1])pts.push(p);d=e;p=q}while(p[0]!==s[0]||p[1]!==s[1]);
      const n=pts.length,a=pts[n-1],b=pts[0],c=pts[1];if((b[0]-a[0])*(c[1]-b[1])===(b[1]-a[1])*(c[0]-b[0]))pts.shift();
      cont.push(pts.map(([x,y])=>[x*100,y*100]))}
    map.push([ch.codePointAt(0),glyphs.length]);glyphs.push({adv:(w+1)*100,cont})}
  map.sort((a,b)=>a[0]-b[0]);
  class W{b=[];u8(v){this.b.push(v&255);return this}u16(v){return this.u8(v>>8).u8(v)}u32(v){return this.u16(v>>>16).u16(v&65535)}raw(a){for(const v of a)this.b.push(v);return this}}
  const T={},glyf=new W,loca=new W;let mp=0,mc=0,box=[0,0,0,0];
  const lsb=[];
  for(const g of glyphs){loca.u32(glyf.b.length);if(!g.cont.length){lsb.push(0);continue}
    const all=g.cont.flat(),xs=all.map(p=>p[0]),ys=all.map(p=>p[1]),b=[Math.min(...xs),Math.min(...ys),Math.max(...xs),Math.max(...ys)];lsb.push(b[0]);
    box=[Math.min(box[0],b[0]),Math.min(box[1],b[1]),Math.max(box[2],b[2]),Math.max(box[3],b[3])];mp=Math.max(mp,all.length);mc=Math.max(mc,g.cont.length);
    glyf.u16(g.cont.length);b.forEach(v=>glyf.u16(v));let n=-1;for(const c of g.cont){n+=c.length;glyf.u16(n)}glyf.u16(0);all.forEach(()=>glyf.u8(1));
    for(const ax of [0,1]){let q=0;for(const p of all){glyf.u16(p[ax]-q);q=p[ax]}}while(glyf.b.length%4)glyf.u8(0)}
  loca.u32(glyf.b.length);T.glyf=glyf;T.loca=loca;
  T.hmtx=new W;glyphs.forEach((g,i)=>T.hmtx.u16(g.adv).u16(lsb[i]));
  const maxAdv=Math.max(...glyphs.map(g=>g.adv)),avg=Math.round(glyphs.reduce((a,g)=>a+g.adv,0)/glyphs.length);
  T.head=new W().u32(0x10000).u32(0x10000).u32(0).u32(0x5F0F3CF5).u16(3).u16(1000).u32(0).u32(0).u32(0).u32(0);box.forEach(v=>T.head.u16(v));T.head.u16(bold?1:0).u16(8).u16(2).u16(1).u16(0);
  T.hhea=new W().u32(0x10000).u16(800).u16(-200).u16(0).u16(maxAdv).u16(0).u16(0).u16(box[2]).u16(1).u16(0).u16(0);for(let i=0;i<5;i++)T.hhea.u16(0);T.hhea.u16(glyphs.length);
  T.maxp=new W().u32(0x10000).u16(glyphs.length).u16(mp).u16(mc).u16(0).u16(0).u16(1);for(let i=0;i<8;i++)T.maxp.u16(0);
  const fam='Resetto Pixel',sub=bold?'Bold':'Regular',names=[[1,fam],[2,sub],[3,`${fam} ${sub} 1`],[4,`${fam} ${sub}`],[5,'Version 1.0'],[6,`ResettoPixel-${sub}`]];
  const nm=new W().u16(0).u16(names.length).u16(6+12*names.length),st=new W;for(const [id,s] of names){nm.u16(3).u16(1).u16(0x409).u16(id).u16(s.length*2).u16(st.b.length);[...s].forEach(c=>st.u16(c.charCodeAt(0)))}T.name=nm.raw(st.b);
  T.post=new W().u32(0x30000).u32(0).u16(-100).u16(100).u32(0).u32(0).u32(0).u32(0).u32(0);
  T['OS/2']=new W().u16(4).u16(avg).u16(bold?700:400).u16(5).u16(0);for(const v of [650,600,0,75,650,600,0,350,100,300])T['OS/2'].u16(v);T['OS/2'].u16(0).raw(new Array(10).fill(0)).u32(1).u32(0).u32(0).u32(0).raw([82,83,84,79]).u16(bold?0x20:0x40).u16(map[0][0]).u16(map.at(-1)[0]).u16(800).u16(-200).u16(0).u16(800).u16(200).u32(1).u32(0).u16(500).u16(700).u16(0).u16(32).u16(1);
  const segs=map.length+1,p2=2**Math.floor(Math.log2(segs)),c4=new W().u16(4).u16(16+8*segs).u16(0).u16(segs*2).u16(p2*2).u16(Math.log2(p2)).u16(segs*2-p2*2);
  map.forEach(m=>c4.u16(m[0]));c4.u16(0xffff).u16(0);map.forEach(m=>c4.u16(m[0]));c4.u16(0xffff);map.forEach(m=>c4.u16(m[1]-m[0]));c4.u16(1);for(let i=0;i<segs;i++)c4.u16(0);
  T.cmap=new W().u16(0).u16(1).u16(3).u16(1).u32(12).raw(c4.b);
  const tags=Object.keys(T).sort(),sum=b=>{let s=0;for(let i=0;i<b.length;i+=4)s=(s+(((b[i]||0)<<24|(b[i+1]||0)<<16|(b[i+2]||0)<<8|(b[i+3]||0))>>>0))>>>0;return s};
  const nT=tags.length,q=2**Math.floor(Math.log2(nT)),h=new W().u32(0x10000).u16(nT).u16(q*16).u16(Math.log2(q)).u16(nT*16-q*16);let off=12+16*nT;const body=new W;let headOff=0;
  for(const t of tags){const b=T[t].b,len=b.length;if(t==='head')headOff=off;h.raw([...t].map(c=>c.charCodeAt(0))).u32(sum(b)).u32(off).u32(len);body.raw(b);off+=len;while(off%4){body.u8(0);off++}}
  const out=Buffer.from([...h.b,...body.b]);out.writeUInt32BE((0xB1B0AFBA-sum(out))>>>0,headOff+8);return out}
const out=new URL('../Resources/Fonts/',import.meta.url);fs.mkdirSync(out,{recursive:true});for(const bold of [false,true])fs.writeFileSync(new URL(`ResettoPixel-${bold?'Bold':'Regular'}.ttf`,out),build(bold));
