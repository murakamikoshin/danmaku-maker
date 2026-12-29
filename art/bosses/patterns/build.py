"""ボス専用技のプレビューHTMLと仕様書を作る: python3 build.py <出力先.html>"""
import base64, json, os, sys
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ART = os.path.dirname(HERE); REPO = os.path.dirname(os.path.dirname(ART))
sys.path.insert(0, HERE)
from spec import BULLETS, BOSSES, PATTERNS
b64 = lambda p: 'data:image/png;base64,' + base64.b64encode(open(p, 'rb').read()).decode()
frames, bosses = {}, []
sheets = {}      # 色の番号の絵を持つボス(竜王・羊王)
for bid, name, origin in BOSSES:
    fr = {}
    if os.path.exists(f'{ART}/{bid}/sheets'):
        # 動きが多く、姿が4つあるボス(竜王・羊王): 色の番号の絵(sheets)と色の表(forms.json)を入れて、ページの中で塗り分ける
        anim = json.load(open(f'{ART}/{bid}/anim.json')); forms = json.load(open(f'{ART}/{bid}/forms.json'))['forms']
        sheets[bid] = dict(id=bid, anim=anim, forms=forms, sheets={a: b64(f'{ART}/{bid}/sheets/{a}.png') for a in anim['anims']})
        frames[bid] = {}
        bosses.append(dict(id=bid, name=name, origin=origin, w=anim['w'], h=anim['h'], ms=anim['frame_ms'], forms=[dict(id=f['id'], name=f['name']) for f in forms]))
        continue
    mp = f'{ART}/{bid}/anim.json'; meta = json.load(open(mp)) if os.path.exists(mp) else {}   # コマ数・速さがふつうと違うボス
    for st, n in (('idle', 8), ('windup', 4), ('attack', 4), ('recover', 2)):
        n = meta.get('counts', {}).get(st, n)
        fr['normal:' + st] = [b64(f'{ART}/{bid}/{bid}_{st}_{i}.png') for i in range(n)]
        aw = 'idle_awakened' if st == 'idle' else st + '_awakened'
        fr['awake:' + st] = [b64(f'{ART}/{bid}/{bid}_{aw}_{i}.png') for i in range(n)]
    frames[bid] = fr
    w, h = Image.open(f'{ART}/{bid}/{bid}_idle_0.png').size
    bosses.append(dict(id=bid, name=name, origin=origin, w=w, h=h, ms=meta.get('frame_ms', 120)))
spec = dict(bosses=bosses, patterns=PATTERNS, bullets=BULLETS)
html = open(f'{HERE}/template.html').read()
html = (html.replace('__SPEC__', json.dumps(spec, ensure_ascii=False)).replace('__FRAMES__', json.dumps(frames))
        .replace('__SHEETS__', json.dumps(sheets)).replace('__SHIP__', b64(f'{REPO}/art/rewards/ace_steel/ace_steel_1.png')).replace('__ENGINE__', open(f'{HERE}/engine.js').read()))
open(sys.argv[1], 'w').write(html)
print('html', len(html) // 1024, 'KB')

# 仕様書
L = ['# ボス専用の技(限定弾幕パターン)', '',
     '堕天使と同じ仕組みで、**そのボスを選んでいるときだけステージに置ける技**を、ほかのボスに5つずつ。',
     '弾の見た目も、ボスごとに専用のものを使う。動くプレビューは `art/bosses/patterns/`(`python3 build.py 出力.html` で作れる)。', '',
     '## 決まりごと(堕天使と同じ)', '',
     '- `Pattern` に case を足す(並びは変えず、必ず後ろに足す)。`Pattern.<ボス>` の一覧と `bossCharacter` に入れて、そのボスを選んでいるときだけ置けるようにする',
     '- 覚醒すると、同じ技が強くなる(`awakened` を見る)。ぷにまるだけは、覚醒で技そのものが別物になる',
     '- サーバー(`fullsim.ts`)にも同じ計算を入れ、`validate.ts` で「そのボスにだけ置ける技」を検査する。照合は `FixtureExportTests`',
     '- 数値は見栄えで決めたもの。60fps の px/フレーム で書いているので、Swift では 1/120 秒のステップに直す(`v * 60` が px/秒)',
     '- ぷにまるの覚醒の技名は、ショップ・選択画面・未所持のテストプレイでは出さない(秘密の方針)', '',
     '## 専用の弾', '',
     '今の弾は `color` 0〜4(5色)だけなので、弾の見た目を表す番号を足す必要がある(例: `Bullet.look`)。当たり判定は見た目とは別に半径で持つ。', '',
     '| 弾 | ボス | 当たりの半径(px) | 見た目 |', '|---|---|---|---|']
bname = {b[0]: b[1] for b in BOSSES}
for k, v in BULLETS.items():
    L.append(f"| {v['name']}(`{k}`) | {bname[v['boss']]} | {v['r']} | {v['note']} |")
for bid, name, origin in BOSSES:
    L += ['', f'## {name}', '', f'発射位置(絵の中のドット): {origin}', '']
    for i, p in enumerate(PATTERNS[bid], 1):
        L += [f"### {i}. {p['card']}" + ('(看板技)' if p.get('sig') else ''), '',
              f"- case: `{p['id']}`",
              f"- 弾: " + ('、'.join(BULLETS[t]['name'] for t in p['bullets']) or 'なし(範囲攻撃だけ)'),
              *([f"- 構えの動き: {p.get('windup', p['anim'])} / 技中の動き: {p['anim']}({'art/bosses/sheep/model/moves.js' if bid == 'sheep' else 'art/bosses/dragon/moves.py'})", f"- 構えで何が来るか: {p['tell']}", '- 特別な効果: ' + '、'.join(p['tags'])] if p.get('anim') else []),
              f"- 動き: {p['desc']}",
              f"- 覚醒: {p['awake']}",
              f"- 数値: {p['params']}", '']
L += ['## 避けられるかの注意', '',
      '- 壁の技(九尾「千本鳥居」、死神「デッドライン」)は、通り道を1列ごとに最大80pxまでしかずらさない。画面の端から50px以内には出さない',
      '- 機神のビームは固定から発射まで14フレーム。13px動けば避けられる',
      '- 死神「三日月の大鎌」は、止まってから30フレーム待つので読める。覚醒は2重になるので、刃の列に隙間を2か所あける',
      '- 死神「冥府の鎖」は、伸びる前に20フレーム予告線を出す',
      '- ぷにまる覚醒「位相のずれ」は、移動先に30フレーム前から印を出し、自機から40px以内には出さない(前に話した救済をはじめから入れた)',
      '- ドラゴンの技は、弾より「範囲攻撃・本体の体当たり・自機を動かす効果」が中心。ゲーム本体に新しい仕組みが要る: 範囲攻撃(四角・円・輪・安全地帯)、ボス本体の移動と当たり判定、自機を流す風・引き寄せ、バインド(動けない)、即死、覚醒3段階',
      '- ドラゴン「劫火の咆哮」: 炎の柱は自機に近い壁の側から出て、広い側へ追う。追う速さ(400px 先で約1.7px/フレーム)は自機(3.3)より遅く、壁に届く前に撃ち終わる',
      '- ドラゴン「強襲」「滑空」: 本体が当たる範囲は、来る前に円・帯で予告する。帯は自機の高さに出るが、上下どちらかに必ず逃げ場を残す',
      '- ドラゴンは覚醒が3段階(`lv` 0 通常 / 1 蒼炎 / 2 紫電 / 3 白金)。同じ技が、姿が進むほど強くなる(回数・大きさ・速さ・予告の短さ。各技の「覚醒すると」に 通常 → 覚醒1 → 覚醒2 → 覚醒3 の順で書いてある)。engine.js では `V(通常, 覚醒1, 覚醒2, 覚醒3)` で段階ごとの値を書いている',
      '- ドラゴンの炎の見た目(試射場)は「熱の地図」で描いている: 攻撃が熱を置く → 毎コマ少し冷めながら上へのぼる → 熱さに応じた7段の色で塗る(template.html の fireEmit / fireStep)。爆発の瞬間は、画面が寄る・数コマ止まる・集中線。ゲーム本体で作るなら SpriteKit のシェーダーか、同じ考え方の小さな計算で',
      '- ドラゴン「竜の威圧」: 輪の抜け道は自機から 0.3〜0.55rad の所。バインド中に大火球が来るので、輪に当たるとほぼ連続で食らう(意図した強さ)',
      '- ドラゴン「竜尾一閃」: 帯は画面の上端・下端に寄せない(上下どちらにも逃げ場を残す)',
      '- ドラゴン「メギドの火」は即死。安全な輪は、予告の時間(85〜115フレーム。姿が進むほど短い)で必ず届く範囲に出すこと(試射場ではまだ距離の検査をしていない)',
      '- 羊王(未年の期間限定)は、ほかのボス・本体のパターンと仕組みが被らないように作ってある。覚醒は竜王と同じ3段階(`lv` 0 通常 / 1 宵闇 / 2 悪夢 / 3 金羊毛)',
      '- 羊王で、ゲーム本体に新しく要る仕組みは2つ: (1)「まどろみの刻」= 弾ごとの印 `dream`。その弾は「このフレームに自機が動いた距離 ÷ 3.3(0〜1)」だけ進む。(2)「正夢・逆夢」= 弾ごとの印 `pol`(0 昼 / 1 夜)。技が持つ今の時間 `phase` と同じ弾だけ当たる。どちらもサーバー(`fullsim.ts`)に同じ計算が要る',
      '- 羊王のほかの技は、今ある仕組みの組み合わせ: 「一富士二鷹三茄子」の山 = 範囲攻撃(四角)を8段、「初日の出」の影 = 安全地帯(円)を扇に並べて毎フレーム動かす(即死ではなく、ふつうの被弾)、「のびる餅」= 2つの弾のあいだの線分(竜王の炎の柱と同じ当たり判定で、長さと向きを毎フレーム変える)、「金羊毛の大玉」= 本体の当たり(半径を毎フレーム変える)',
      '- 羊王の見た目だけの仕組み(当たり判定に関係しない): ひつじ雲(弾の上・自機の下に描く)、大玉のあいだの本体の絵の大きさ(0.5〜1倍)、子羊が跳んでいる間の絵(大きく・影つき)。子羊が跳んでいる間は当たらない(柵から ±jump px の間)',
      '- 羊王「羊が一匹、羊が二匹」: 柵は、自機が走って間に合う時間より後に壁が着くように出す(engine.js の lead)。壁は2列を半分ずらしてあり、すき間は抜けられない',
      '- 羊王「おみくじ」: くじの中身と入れ替えは乱数で決まるので、サーバーと同じ種で同じ結果になるようにする。引くくじは「選ぶ時間が終わった瞬間の自機の列」',
      '- 弾数が多い技(魔女「渦潮」、九尾「天気雨」覚醒、ぷにまる「螺旋の腕」)は `DanmakuConfig.maxBullets` と負荷を確認する']
open(f'{REPO}/docs/BOSS_EXCLUSIVE_PATTERNS.md', 'w').write('\n'.join(L) + '\n')
print('doc ok')
