const pending=[];
function el(tag,cls,parent,html){const e=document.createElement(tag);if(cls)e.className=cls;if(html!=null)e.innerHTML=html;if(parent)parent.appendChild(e);return e}
// PixelRect(アーケード): 2段の階段の角を、多角形で
function stair(w,h,r,ins=0){const u=r<4?0:Math.min(r>=14?3:(r>=8?2:1.5),Math.min(w,h)/6);const x0=ins,y0=ins,x1=w-ins,y1=h-ins;if(u===0)return `polygon(${x0}px ${y0}px,${x1}px ${y0}px,${x1}px ${y1}px,${x0}px ${y1}px)`;
  const p=[[x0+2*u,y0],[x1-2*u,y0],[x1-2*u,y0+u],[x1-u,y0+u],[x1-u,y0+2*u],[x1,y0+2*u],[x1,y1-2*u],[x1-u,y1-2*u],[x1-u,y1-u],[x1-2*u,y1-u],[x1-2*u,y1],[x0+2*u,y1],[x0+2*u,y1-u],[x0+u,y1-u],[x0+u,y1-2*u],[x0,y1-2*u],[x0,y0+2*u],[x0+u,y0+2*u],[x0+u,y0+u],[x0+2*u,y0+u]];
  return 'polygon('+p.map(a=>a[0].toFixed(2)+'px '+a[1].toFixed(2)+'px').join(',')+')'}
// 板: 塗り + ふち(内側)。shadow は、下にずらした濃い影(hardShadow)
function panel(parent,cls,r,fill,edge,lw,shadow){const e=el('div','px '+(cls||''),parent);const bg=el('div','bg',e);const ct=el('div','ct',e);pending.push(()=>{const w=e.offsetWidth,h=e.offsetHeight;
  if(shadow){const s=el('div','abs');s.style.cssText=`left:0;top:${shadow}px;width:${w}px;height:${h}px;background:rgba(0,0,0,.55);clip-path:${stair(w,h,r)};z-index:0`;e.insertBefore(s,bg)}
  bg.style.clipPath=stair(w,h,r);bg.style.background=edge&&lw?edge:fill;bg.style.zIndex=1;ct.style.zIndex=3;
  if(edge&&lw){const i=el('div','in');i.style.cssText=`left:0;top:0;width:${w}px;height:${h}px;background:${fill};clip-path:${stair(w,h,r,lw)};z-index:2`;e.insertBefore(i,ct);
    for(const b of e.querySelectorAll(':scope>.band')){b.style.clipPath=stair(w,h,r,lw);b.style.width=w+'px';b.style.background=`linear-gradient(90deg,${b.dataset.c} 6px,transparent 6px)`;b.style.zIndex=2;e.insertBefore(b,ct)}}});return {e,ct}}

function drawStatus(){(function(){const cv=document.getElementById('status'),c=cv.getContext('2d');if(window.DEV==='ipad'){cv.width=2048;cv.height=48;cv.style.cssText='width:1024px;height:24px';c.scale(2,2)}else c.scale(3,3);
if(window.DEV==='ipad'){ // iPad の上の帯(時刻・Wi-Fi・電池)
  c.fillStyle='#fff';c.font='600 12.5px "Noto Sans CJK JP"';c.textBaseline='middle';c.textAlign='left';c.fillText('9:41',22,12.5);
  c.save();c.translate(946,17);c.strokeStyle='#fff';c.lineCap='round';c.lineWidth=1.7;for(let i=1;i<=2;i++){c.beginPath();c.arc(0,0,i*3.3+0.5,-Math.PI*0.75,-Math.PI*0.25);c.stroke()}c.beginPath();c.arc(0,-0.5,1.4,0,7);c.fill();c.restore();
  c.textAlign='right';c.font='500 12px "Noto Sans CJK JP"';c.fillText('100%',985,12.5);
  c.strokeStyle='rgba(255,255,255,.4)';c.lineWidth=1;c.beginPath();c.roundRect(989.5,7,21,10.5,3);c.stroke();c.fillStyle='rgba(255,255,255,.45)';c.beginPath();c.roundRect(1012,10.5,1.3,3.5,.7);c.fill();
  c.fillStyle='#fff';c.beginPath();c.roundRect(991,8.5,18,7.5,1.8);c.fill();return}

  c.fillStyle='#fff';c.font='600 17px "Noto Sans CJK JP"';c.textBaseline='middle';c.textAlign='center';c.fillText('9:41',78,33);
  c.fillStyle='#000';c.beginPath();c.roundRect(152,11,126,37,18.5);c.fill();
  c.fillStyle='#fff';for(let i=0;i<4;i++){c.beginPath();c.roundRect(324+i*5,37-(4+i*2.6),3.2,4+i*2.6,1);c.fill()}
  c.save();c.translate(357,37);c.strokeStyle='#fff';c.lineCap='round';c.lineWidth=2.1;for(let i=1;i<=2;i++){c.beginPath();c.arc(0,0,i*4.2+0.6,-Math.PI*0.75,-Math.PI*0.25);c.stroke()}c.beginPath();c.arc(0,-0.6,1.7,0,7);c.fill();c.restore();
  c.strokeStyle='rgba(255,255,255,.4)';c.lineWidth=1;c.beginPath();c.roundRect(372.5,26.5,24,12,3.6);c.stroke();c.fillStyle='rgba(255,255,255,.45)';c.beginPath();c.roundRect(398,30.5,1.5,4,.8);c.fill();
  c.fillStyle='#fff';c.beginPath();c.roundRect(374.3,28.3,20.4,8.4,2.2);c.fill()})();
}
