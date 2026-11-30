// 使い方: node world_frames.cjs [クリア条件=survive] [行数=8] [秒=5]   → ../play/world.js
// world_popular.json(fetch_world.py が作る)から一覧用のデータを作る。左の小さな見本は、各ステージをアプリと同じ計算で数秒進めた瞬間。
const fs=require('fs'),path=require('path');const S=require('./fullsim.cjs');
const all=JSON.parse(fs.readFileSync(path.join(__dirname,'world_popular.json'),'utf8'));
const mode=process.argv[2]||'survive', n=+(process.argv[3]||8), T=+(process.argv[4]||5);
const rows=all.filter(s=>!mode||s.mode===mode).slice(0,n).map(s=>{
  const sim=S.createSim(s,'standard');sim.setInvincible(true);
  const target=Math.round((T+1.2)*120);while(sim.outcome==='playing'&&sim.tick<target)sim.step(0,0);
  const sp=sim.specNow;
  return {id:s.id,name:s.name,authorName:s.authorName,mode:s.mode,durationSec:s.durationSec,bossHp:s.bossHp,waves:(s.waves||[]).length,
    lifeMode:s.lifeMode||null,lifeCount:s.lifeCount||null,plays:s.plays||0,clears:s.clears||0,likes:s.likes||0,comments:s.comments||0,
    themeBullets:s.themeBullets||'classic',themeBackground:s.themeBackground||'classic',noPreview:s.noPreview===true,pv:s.pv===true&&(s.pvv||0)>=2,
    boss:sp.boss?{...sim.bossPos,look:sp.look}:null,
    bullets:sim.bullets.map(b=>({x:+b.x.toFixed(1),y:+b.y.toFixed(1),vx:+b.vx.toFixed(3),vy:+b.vy.toFixed(3),k:b.color,s:b.script,l:b.look??0,r:b.radius??0,sc:b.sc??1,age:+b.age.toFixed(2),hl:b.homeLeft,ms:b.maxSpeed}))};
});
fs.writeFileSync(path.join(__dirname,'../play/world.js'),'window.WORLD='+JSON.stringify(rows)+';');
for(const r of rows)console.log(r.id,r.name,'|',r.authorName,'| 弾',r.bullets.length);
