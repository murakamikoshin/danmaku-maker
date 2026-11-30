// 使い方: node frame.cjs <公式ステージID> <秒>   → ../play/<ID>_<秒>.js
// 公式ステージを、アプリと同じ計算で指定の秒まで進めて、その瞬間の弾・自機・ボスを書き出す。
// 自機は動かさず無敵で進め、最後の 0.4 秒で、弾と重ならない近くの場所へ動かす(弾の出方は計算どおり)。
const fs=require('fs'),path=require('path');const S=require('./fullsim.cjs');
const stages=JSON.parse(fs.readFileSync(path.join(__dirname,'../../../DanmakuApp/Resources/official_stages.json'),'utf8'));
const [id,sec]=process.argv.slice(2);
const e=stages.find(s=>s.id===id);const st=e.stage;
const sim=S.createSim(st,'standard');sim.setInvincible(true);
const target=Math.round((+sec+1.2)*120);
while(sim.outcome==='playing'&&sim.tick<target-48) sim.step(0,0);
const clear=(x,y)=>{let m=1e9;for(const b of sim.bullets){const d=Math.hypot(b.x+b.vx*0.4-x,b.y+b.vy*0.4-y)-(b.radius||0);if(d<m)m=d}return m};
let best={x:sim.player.x,y:sim.player.y,s:-1};
for(let dx=-60;dx<=60;dx+=4)for(let dy=-40;dy<=30;dy+=4){const x=sim.player.x+dx,y=sim.player.y+dy;const s=Math.min(clear(x,y),26)-Math.hypot(dx,dy)*0.05;if(s>best.s)best={x,y,s}}
const steps=48;const ux=(best.x-sim.player.x)/steps/0.25,uy=(best.y-sim.player.y)/steps/0.25;let ax=0,ay=0;
while(sim.outcome==='playing'&&sim.tick<target){ax+=ux;ay+=uy;const mx=Math.trunc(ax),my=Math.trunc(ay);ax-=mx;ay-=my;sim.step(mx,my)}
const sp=sim.specNow;const r=S.mulberry(7);const stars=[];for(let i=0;i<70;i++){const x=r()*360,y=r()*540,s=r()*1.4+0.3,v=r()*30+10;stars.push({x,y:(y+sim.t*v)%540,s})}
const out={id,name:e.name,mode:st.mode,limit:st.durationSec,hpMax:sp.hp,hp:sim.hp,phase:sim.phase,phases:sp.phases,awakened:sp.boss&&sp.awaken!==undefined&&sim.phase>=sp.awaken,look:sp.look,isBoss:sp.boss,
 t:sim.t,waveT:sim.waveT,outcome:sim.outcome,player:sim.player,boss:sim.bossPos,stars,
 bullets:sim.bullets.map(b=>({x:+b.x.toFixed(2),y:+b.y.toFixed(2),vx:+b.vx.toFixed(1),vy:+b.vy.toFixed(1),k:b.color,s:b.script,l:b.look??0,r:b.radius??0,sc:b.sc??1,age:+b.age.toFixed(2),u1:b.u1})),
 shots:sim.shots.map(x=>({x:x.x,y:x.y,d:x.damage}))};
const outPath=path.join(__dirname,'../play',`${id}_${sec}.js`);
fs.writeFileSync(outPath,'window.FRAME='+JSON.stringify(out)+';');
console.log(outPath,e.name.ja,'t',sim.t.toFixed(2),sim.outcome,'hp',sim.hp,'段階',sim.phase,'弾',sim.bullets.length);
