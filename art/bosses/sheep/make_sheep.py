"""羊王(未年の神獣。2027年の期間限定ボス)を書き出す: python3 make_sheep.py
ほかのボスと作り方が違う(Koshin の指示「竜王くらい力を入れる・めちゃくちゃ高クオリティ・ぬるぬる動く・three.js を使ってよい」):
- 元絵は無い。3Dモデル(model/sheep3d.js、three.js)を動かし(model/moves.js)、1コマずつドット絵にする(sheepkit.py)
- 動き: 待機48コマ + 技ごとの動き10種類(構え12・技中16〜24・硬直6)。1コマ 0.04 秒。形ごと動く(首を振る・立ち上がる・回る・丸まって転がる)
- 姿は4つ: 通常(白雲) / 覚醒1 宵闇 / 覚醒2 悪夢 / 覚醒3 金羊毛。絵は「色の番号」で1組だけ持ち、姿ごとの色の表(forms.json)で塗る(竜王と同じ形式)
出力:
  sheets/<動き>.png   色の番号の絵を並べたもの(赤の値 = 番号 × 6。1行8コマ)。試射場・ボス図鑑はこれと forms.json から4つの姿を作る
  forms.json / anim.json   色の表 / コマ数・大きさ・速さ・発射位置
  sheep_<状態>_<コマ>.png  ほかのボスと同じ名前の絵(通常と覚醒1。構え・技中・硬直は「数える」の動き)
  gif/                      確認用(待機だけ。技ごとの動きは _raw/gif/ にできる)
要るもの: pip の playwright、model/ で npm install(three.js)。下描き(3Dの出力)は _raw/ に覚えておく(model/ を直すと作り直す)"""
import sys, os, json, math, time
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sheepkit as K
from sheepkit import FW, FH, FX1, FX2, FXW, AURA_RIM, AURA_A, AURA_B, AURA_P
ID = 'sheep'; FRAME_MS = 40

# ---------- 姿ごとの色の表(通常は sheepkit.FORMS[0]) ----------
N0 = K.FORMS[0]['colors']
def form(id, name, over, fx, aura):
    c = {k: v for k, v in N0.items() if k <= 28}; c.update(over); return K._f(id, name, c, fx, aura)
FORMS = [
 K.FORMS[0],
 form('awake1', '覚醒1 宵闇', {1: (214, 222, 255), 2: (158, 168, 238), 3: (104, 106, 196), 4: (60, 58, 120), 5: (34, 30, 78), 6: (16, 14, 44), 7: (240, 248, 255), 8: (164, 190, 240), 9: (92, 108, 184),
     10: (120, 240, 255), 11: (10, 20, 60), 12: (120, 150, 255), 13: (64, 70, 180), 14: (214, 222, 255), 15: (158, 168, 238), 16: (255, 244, 170), 17: (214, 178, 92), 18: (110, 200, 200), 19: (50, 110, 150),
     20: (80, 86, 164), 21: (50, 52, 120), 22: (28, 28, 80), 23: (210, 236, 255), 24: (110, 150, 232), 25: (150, 130, 210), 26: (50, 20, 80), 27: (240, 248, 255), 28: (120, 140, 210)},
    ((90, 170, 255), (190, 236, 255)), ((150, 220, 255), (60, 90, 200), (130, 190, 255), (200, 240, 255))),
 form('awake2', '覚醒2 悪夢', {1: (96, 64, 136), 2: (58, 34, 94), 3: (30, 14, 54), 4: (246, 232, 240), 5: (204, 164, 196), 6: (130, 86, 140), 7: (255, 130, 180), 8: (210, 44, 116), 9: (112, 14, 72),
     10: (255, 50, 70), 11: (40, 0, 10), 12: (255, 90, 220), 13: (150, 30, 140), 14: (200, 170, 230), 15: (130, 96, 180), 16: (200, 255, 96), 17: (96, 176, 52), 18: (150, 70, 190), 19: (80, 30, 120),
     20: (130, 44, 120), 21: (82, 22, 88), 22: (46, 10, 56), 23: (255, 140, 236), 24: (176, 44, 164), 25: (210, 110, 150), 26: (90, 0, 30), 27: (255, 130, 180), 28: (160, 30, 96)},
    ((230, 60, 200), (255, 170, 244)), ((255, 110, 236), (120, 30, 150), (255, 150, 250), (255, 200, 250))),
 form('awake3', '覚醒3 金羊毛', {1: (255, 246, 196), 2: (255, 208, 100), 3: (220, 142, 42), 4: (214, 62, 64), 5: (150, 28, 52), 6: (88, 12, 38), 7: (255, 255, 255), 8: (255, 232, 206), 9: (232, 168, 150),
     10: (255, 255, 224), 11: (120, 30, 20), 12: (240, 60, 60), 13: (160, 24, 44), 14: (255, 255, 255), 15: (255, 226, 200), 16: (255, 170, 60), 17: (220, 104, 30), 18: (110, 200, 110), 19: (50, 130, 84),
     20: (255, 220, 196), 21: (255, 164, 134), 22: (216, 100, 112), 23: (255, 255, 255), 24: (255, 216, 110), 25: (255, 170, 160), 26: (110, 10, 30), 27: (255, 255, 255), 28: (240, 190, 150)},
    ((255, 200, 70), (255, 246, 190)), ((255, 240, 150), (255, 190, 60), (255, 236, 150), (255, 255, 255))),
]

# ---------- 光の効果(色の番号で描く) ----------
def put(im, x, y, c, over=True):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < FW and 0 <= y < FH and (over or im[y, x] == 0): im[y, x] = c
def line(im, x0, y0, x1, y1, c, over=True):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for k in range(n + 1): t = k / max(1, n); put(im, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c, over)
def star(im, x, y, size, c1=FX1, c2=FX2, over=True):
    for k in range(1, size + 1):
        cc = c1 if k > size // 2 else c2
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)): put(im, x + dx, y + dy, cc, over)
    if size >= 3:
        for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)): put(im, x + dx, y + dy, c2, over)
    put(im, x, y, FXW, over)
def arc(im, x, y, rx, ry, a0, a1, c, over=True, gap=0):
    n = max(6, int(abs(a1 - a0) * max(rx, ry)))
    for k in range(n + 1):
        if gap and (k // gap) % 2: continue
        a = a0 + (a1 - a0) * k / n; put(im, x + math.cos(a) * rx, y + math.sin(a) * ry, c, over)
def ring(im, x, y, r, c, over=True, gap=0): arc(im, x, y, r, r, 0, 2 * math.pi, c, over, gap)
def disc(im, x, y, r, c, over=True):
    yy, xx = np.ogrid[0:FH, 0:FW]; m = (xx - x) ** 2 + (yy - y) ** 2 <= r * r
    if not over: m &= im == 0
    im[m] = c
def converge(im, x, y, r, n, ph, over=False):
    for k in range(n):
        a = 2 * math.pi * k / n + ph
        put(im, x + math.cos(a) * r, y + math.sin(a) * r, FX2 if k % 2 else FX1, over); put(im, x + math.cos(a) * (r + 2), y + math.sin(a) * (r + 2), FX1, over)
def rays(im, x, y, r0, r1, n, ph, c, over=False, a0=0.0, a1=2 * math.pi):
    for k in range(n):
        a = a0 + (a1 - a0) * (k + 0.5) / n + ph
        line(im, x + math.cos(a) * r0, y + math.sin(a) * r0, x + math.cos(a) * r1, y + math.sin(a) * r1, c, over)
def orb(im, x, y, r, i=0):
    disc(im, x, y, r, FX1); disc(im, x, y, max(1, r * 0.66), FX2); disc(im, x, y, max(0.6, r * 0.34), FXW)
    L = r * (1.7 + 0.25 * (i % 2))
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): line(im, x + dx * r, y + dy * r, x + dx * L, y + dy * L, FX2)
ZG = {3: ["###", ".#.", "###"], 5: ["#####", "...#.", "..#..", ".#...", "#####"], 7: ["#######", ".....#.", "....#..", "...#...", "..#....", ".#.....", "#######"]}
def zzz(im, x, y, size, c):
    for j, row in enumerate(ZG[size]):
        for i, ch in enumerate(row):
            if ch == '#': put(im, x + i, y + j, c, False)
hs = lambda i, s: (math.sin(i * 127.1 + s * 311.7) * 43758.5453) % 1

def effects(im, anim, i, n, p, mk):
    fx = p.get('fx'); k = p.get('k') or 0
    if not isinstance(fx, str): return
    M = lambda key: (mk[key][0], mk[key][1])
    if fx == 'gather':
        x, y = M(p.get('at') if isinstance(p.get('at'), str) else 'chest')
        for j in range(3): converge(im, x, y, max(4, 44 - 32 * k - j * 7 + (i % 2)), 9 + j * 2, i * 0.4 * (1 if j % 2 else -1) + j, over=p.get('at') != 'halo' and j == 0 and k > 0.5)
        if p.get('at') != 'halo': orb(im, x, y, 1.2 + 4.0 * k, i)
        if k > 0.6: ring(im, x, y, 10 + (i % 3) * 5, FX2, over=False, gap=2)
    elif fx == 'count':
        b = p.get('beat') or 0
        if b < 0.35:                       # 前足が着いた瞬間に、足元で星がはじける
            x, y = M('hoofFR' if i < n // 2 else 'hoofFL'); star(im, x, y - 2, 3 if b < 0.15 else 2); line(im, x - 7, y + 2, x - 4, y + 2, FX2); line(im, x + 4, y + 2, x + 7, y + 2, FX2)
        x, y = M('mouth')
        if b > 0.5:
            for j in range(3): a = -math.pi / 2 + (j - 1) * 0.5; line(im, x + math.cos(a) * 9, y + 6 + math.sin(a) * 9, x + math.cos(a) * 13, y + 6 + math.sin(a) * 13, FX2, False)
    elif fx == 'yawn':
        if k > 0.4:
            x, y = M('mouth')
            for j in range(3): a = -math.pi / 2 + (j - 1) * 0.55; r0 = 8 + 6 * k; line(im, x + math.cos(a) * r0, y + math.sin(a) * r0, x + math.cos(a) * (r0 + 5), y + math.sin(a) * (r0 + 5), FX2, False)
    elif fx == 'doze':
        x, y = M('nose'); g = k / 0.82                                 # 鼻ちょうちん: 鼻の横でふくらんで、はじける
        if g < 1:
            r = 2.5 + 9 * math.sin(g * math.pi / 2) + 0.8 * math.sin(g * 16); cx, cy = x + 5 + r * 0.8, y - 1 + r * 0.25
            disc(im, cx, cy, r, FX2); yy, xx = np.mgrid[0:FH, 0:FW]; im[(im == FX2) & ((xx - cx) ** 2 + (yy - cy) ** 2 <= r * r) & ((xx + yy) % 2 == 0)] = FXW
            ring(im, cx, cy, r, FXW); ring(im, cx, cy, r + 1, FX1, gap=0)
            if r > 4: disc(im, cx - r * 0.4, cy - r * 0.4, max(1, r * 0.22), FXW)
        else:
            cx, cy = x + 14, y + 1; rays(im, cx, cy, 5 + (g - 1) * 30, 9 + (g - 1) * 46, 8, 0.3, FXW, over=True)
        hx, hy = M('hornR')
        for j, sz in enumerate((5, 7, 7)):                               # Zzz がのぼっていく
            u = (k + j / 3) % 1
            if u < 0.9: zzz(im, hx + 2 + u * 22 + math.sin(u * 6 + j) * 3, hy - 2 - u * 40, sz if u > 0.25 else 3, FXW if u < 0.7 else FX2)
    elif fx == 'flip':
        x, y = M('halo')
        for j in range(6):
            a = k * 2 * math.pi + j * math.pi / 3; r = 62 + 5 * math.sin(k * 4 * math.pi + j)
            star(im, x + math.cos(a) * r, y + math.sin(a) * r * 0.8, 3 if j % 2 else 2, over=False)
        for j in range(2): ring(im, x, y, 30 + ((i * 5 + j * 24) % 48), FX1 if j else FX2, over=False, gap=3)
    elif fx == 'shake':
        x, y = M('body')
        for j in range(14):                                               # 飛び散る毛玉(毛の色で描くので、姿ごとに色が変わる)
            u = (k * 3 + hs(j, 1)) % 1; a = (hs(j, 2) - 0.5) * 1.5 + (math.pi if j % 2 else 0); r = 36 + u * 46
            px, py = x + math.cos(a) * r, y + 8 + math.sin(a) * r * 0.7 + u * u * 10
            if u < 0.85: disc(im, px, py, 2.6 - u * 1.6, 1, over=False); put(im, px + 1, py + 1, 2, False)
        for j in range(4): a0 = j * math.pi / 2 + k * 9; arc(im, x, y + 6, 58, 44, a0, a0 + 0.5, FX2, over=False)
    elif fx == 'bleat':
        x, y = M('mouth')
        for j in range(3):                                                # 声の波
            r = 10 + ((i * 3 + j * 11) % 33); arc(im, x, y - 4, r, r * 0.85, -math.pi / 2 - 0.75, -math.pi / 2 + 0.75, FXW if j == 0 else FX2, over=False)
        orb(im, x, y - 1, 2.2 + (i % 2) * 0.6, i)
    elif fx == 'kuji':
        x, y = M('fruit'); hop = p.get('hop') or 0
        if hop > 0.3:
            for j in range(4): a = j * math.pi / 2 + k * 3; star(im, x + math.cos(a) * (9 + hop * 6), y + math.sin(a) * (7 + hop * 5), 2 if j % 2 else 1, over=True)
        if k < 0.14:
            for key in ('hoofFR', 'hoofFL'): hx, hy = M(key); line(im, hx - 8, hy + 2, hx - 4, hy + 2, FX2); line(im, hx + 4, hy + 2, hx + 8, hy + 2, FX2)
    elif fx == 'stomp':
        hit = p.get('hit') or 0
        if hit > 0:
            f = (1 - hit) * 5
            for key in ('hoofFR', 'hoofFL'):
                x, y = M(key); r = 6 + f * 6
                rays(im, x, y + 2, r, r + 9 - f, 9, 0, FXW if f < 2 else (FX2 if i % 2 else FX1), over=True, a0=math.radians(195), a1=math.radians(345))
                arc(im, x, y + 3, r * 1.4, r * 0.35, 0, 2 * math.pi, FX2, over=False)
                if f < 3: orb(im, x, y + 1, 5 - f, i)
            cx, cy = M('cloud')
            for j in range(10):                                           # 雲がはね上がる
                a = hs(j, 3) * math.pi; r = 30 + f * 9 + hs(j, 4) * 22; disc(im, cx + math.cos(a) * r * (1 if j % 2 else -1), cy + 4 - math.sin(a) * (6 + f * 5) + f * f * 0.6, 2.4 - f * 0.3, 20, over=False)
    elif fx == 'spin':
        x, y = M('body')
        for j in range(3):
            a0 = k * 2 * math.pi * 2 + j * 2.1; yy = y - 22 + j * 24
            arc(im, x, yy, 62 - j * 4, 11, a0, a0 + 1.6, FXW if j == 1 else FX2, over=False); arc(im, x, yy + 1, 62 - j * 4, 11, a0 + 0.3, a0 + 1.1, FX1, over=False)
    elif fx == 'roll':
        x, y = M('body')
        for j in range(4):
            a0 = k * 2 * math.pi + j * math.pi / 2; arc(im, x, y, 50, 50, a0, a0 + 0.9, FX2 if j % 2 else FXW, over=False); arc(im, x, y, 54, 54, a0 + 0.2, a0 + 0.7, FX1, over=False)
        for j in range(5): a = -k * 2 * math.pi + j * 1.26; star(im, x + math.cos(a) * 60, y + math.sin(a) * 60, 2 if j % 2 else 1, over=False)
    elif fx == 'dawn':
        x, y = M('halo')
        rays(im, x, y, 78, 108 + (i % 2) * 4, 12, k * math.pi / 6, FX2, over=False)
        rays(im, x, y, 84, 100, 12, k * math.pi / 6 + math.pi / 12, FX1, over=False)
        for j in range(2): ring(im, x, y, 20 + ((i * 6 + j * 30) % 60), FXW if j else FX2, over=False, gap=2)

def aura(im, i):
    """覚醒した姿だけで見える光: 体のふちの点滅、うしろの夢の光の輪(点描)、またたく星、のぼる光の粒。通常の色の表では透明"""
    a = im > 0; out = im.copy()
    near = (np.roll(a, 1, 0) | np.roll(a, -1, 0) | np.roll(a, 1, 1) | np.roll(a, -1, 1)) & ~a
    yy, xx = np.mgrid[0:FH, 0:FW]
    out[near & ((xx + yy + i) % 3 == 0)] = AURA_RIM
    cx, cy = FW / 2, FH / 2 - 4; d = np.hypot(xx - cx, (yy - cy) * 1.15)
    for r0, c, m in ((78, AURA_A, 4), (86, AURA_B, 6)):
        ph = (np.arctan2(yy - cy, xx - cx) * 20 + i * (0.5 if c == AURA_A else -0.4)).astype(int)
        out[(out == 0) & (np.abs(d - r0 - 2 * np.sin(i * 0.26)) < 1.2) & (ph % m < m // 2)] = c
    for k in range(10):
        if (i + k * 5) % 12 < 7:
            ang = hs(k, 1) * 2 * math.pi; r = 64 + hs(k, 2) * 34; x, y = int(cx + math.cos(ang) * r), int(cy + math.sin(ang) * r * 0.8)
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < FW and 0 <= y + dy < FH and out[y + dy, x + dx] == 0: out[y + dy, x + dx] = AURA_P if (dx, dy) == (0, 0) else AURA_A
    for k in range(12):
        x = (k * 37 + 11) % FW; y = FH - 1 - ((i * 3 + k * 29) % FH)
        if out[y, x] == 0: out[y, x] = AURA_P
    return out

def shift(im, sx, sy):
    sx, sy = int(round(sx or 0)), int(round(sy or 0))
    if not sx and not sy: return im
    out = np.zeros_like(im); h, w = im.shape
    out[max(0, sy):h + min(0, sy), max(0, sx):w + min(0, sx)] = im[max(0, -sy):h + min(0, -sy), max(0, -sx):w + min(0, -sx)]
    return out

def raw_frames(st, name):
    """3Dの出力(素材・明るさ・奥行き・部位・目印・姿勢)。_raw/ に覚えておき、model/ のファイルが新しくなったら作り直す"""
    os.makedirs(os.path.join(HERE, '_raw'), exist_ok=True); path = os.path.join(HERE, '_raw', name + '.npz')
    newest = max(os.path.getmtime(os.path.join(K.MODEL, f)) for f in ('sheep3d.js', 'moves.js', 'index.html'))
    if os.path.exists(path) and os.path.getmtime(path) > newest:
        z = np.load(path, allow_pickle=False); meta = json.loads(str(z['meta']))
        return [(z['mat'][i], z['sh'][i], z['dep'][i], z['part'][i], meta[i][0], meta[i][1]) for i in range(len(meta))]
    s = st(); out = []
    for i in range(s.anims[name]):
        mat, sh, dep, part, mk = s.frame(name, i); out.append((mat, sh, dep, part, mk, s.pose(name, i)))
    np.savez_compressed(path, mat=np.array([o[0] for o in out]), sh=np.array([o[1] for o in out]), dep=np.array([o[2] for o in out]), part=np.array([o[3] for o in out]), meta=json.dumps([[o[4], o[5]] for o in out]))
    return out

_stage = []
def stage():
    if not _stage: _stage.append(K.Stage())
    return _stage[0]

def render_all(only=None):
    info = json.load(open(os.path.join(HERE, '_raw', 'info.json'))) if os.path.exists(os.path.join(HERE, '_raw', 'info.json')) and not _stale() else None
    if info is None:
        s = stage(); info = dict(anims=s.anims, moves=s.pg.evaluate('SHEEP.moves')); os.makedirs(os.path.join(HERE, '_raw'), exist_ok=True); json.dump(info, open(os.path.join(HERE, '_raw', 'info.json'), 'w'), ensure_ascii=False)
    frames, marks = {}, {}
    for name, n in info['anims'].items():
        if only and name not in only: continue
        lst = []
        for i, (mat, sh, dep, part, mk, p) in enumerate(raw_frames(stage, name)):
            im = K.pixelize(mat, sh, dep, part, mk, p)
            effects(im, name, i, n, p, mk)
            lst.append(aura(shift(im, p.get('sx'), p.get('sy')), i))
            if i == 0: marks[name] = mk
        frames[name] = lst
    return frames, marks, info
def _stale():
    p = os.path.join(HERE, '_raw', 'info.json'); return os.path.getmtime(p) < max(os.path.getmtime(os.path.join(K.MODEL, f)) for f in ('sheep3d.js', 'moves.js', 'index.html'))

def gif(path, labs, pal, Kx=2, ms=FRAME_MS, crop=None):
    fr = []
    for lab in labs:
        im = Image.new('RGBA', (FW, FH), K.BG + (255,)); im.alpha_composite(K.rgba(lab, pal))
        if crop: im = im.crop(crop)
        fr.append(im.resize((im.width * Kx, im.height * Kx), Image.NEAREST).convert('P', palette=Image.ADAPTIVE, colors=64))
    fr[0].save(path, save_all=True, append_images=fr[1:], duration=ms, loop=0, disposal=2)

def export():
    frames, marks, info = render_all()
    for sub in ('sheets', 'gif'):
        os.makedirs(os.path.join(HERE, sub), exist_ok=True)
        for f in os.listdir(os.path.join(HERE, sub)): os.remove(os.path.join(HERE, sub, f))
    for f in os.listdir(HERE):
        if f.startswith(ID + '_') and f.endswith(('.png', '.gif')): os.remove(os.path.join(HERE, f))
    counts = {}
    for name, lst in frames.items():
        n = len(lst); counts[name] = n; cols = 8; rows = (n + cols - 1) // cols
        sh = np.zeros((rows * FH, cols * FW, 4), np.uint8)
        for k, lab in enumerate(lst):
            y, x = (k // cols) * FH, (k % cols) * FW
            sh[y:y + FH, x:x + FW, 0] = lab * K.LABEL_STEP; sh[y:y + FH, x:x + FW, 3] = np.where(lab > 0, 255, 0)
        Image.fromarray(sh, 'RGBA').save(os.path.join(HERE, 'sheets', name + '.png'), optimize=True)
    json.dump(dict(forms=[dict(id=f['id'], name=f['name'], colors={str(k): list(v) for k, v in f['colors'].items()}) for f in FORMS]), open(os.path.join(HERE, 'forms.json'), 'w'), ensure_ascii=False, indent=1)
    rest = marks['idle']; keys = ('mouth', 'nose', 'chest', 'fruit', 'hornR', 'hornL', 'hoofFR', 'hoofFL', 'halo', 'cloud', 'body', 'eyeR', 'eyeL')
    moves = info['moves']; nW = counts[moves[0]['id'] + '_windup']; nR = counts[moves[0]['id'] + '_recover']
    json.dump(dict(frame_ms=FRAME_MS, w=FW, h=FH, cols=8, counts=dict(idle=counts['idle'], windup=nW, attack=16, recover=nR), moves=moves, anims=counts, extras=[],
                   origins={k: [round(rest[k][0]), round(rest[k][1])] for k in keys}, label_step=K.LABEL_STEP), open(os.path.join(HERE, 'anim.json'), 'w'), ensure_ascii=False, indent=1)
    std = dict(idle='idle', windup='count_windup', attack='count_attack', recover='count_recover')
    for suf, f in (('', FORMS[0]), ('_awakened', FORMS[1])):
        pal = K.palette(f)
        for stt, an in std.items():
            for k, lab in enumerate(frames[an]): K.rgba(lab, pal).save(os.path.join(HERE, f'{ID}_{stt}{suf}_{k}.png'))
    for f in FORMS: gif(os.path.join(HERE, 'gif', f"{f['id']}_idle.gif"), frames['idle'], K.palette(f))
    pal0 = K.palette(FORMS[0])
    for m in moves:
        seq = frames[m['id'] + '_windup'] + frames[m['id'] + '_attack'] * 3 + frames[m['id'] + '_recover'] + frames['idle'][:12]
        os.makedirs(os.path.join(HERE, '_raw', 'gif'), exist_ok=True); gif(os.path.join(HERE, '_raw', 'gif', f"move_{m['id']}.gif"), seq, pal0)      # 技ごとの確認用は、大きいので git に入れない
    total = sum(counts.values())
    open(os.path.join(HERE, 'README.txt'), 'w').write('\n'.join([
        '羊王(sheep) のドット絵 — 未年(2027年)の期間限定ボス', '',
        f'- 1コマ {FW}×{FH} ピクセル(竜王と同じ)、背景は透明。1コマ {FRAME_MS / 1000:g} 秒(25コマ/秒)。拡大は必ず最近傍補間',
        f'- 動きは全部で {len(counts)} 種類・{total} コマ: 待機 {counts["idle"]} コマ + 技ごとの動き {len(moves)} 種類 ×(構え {nW}・技中 16〜24・硬直 {nR})',
        '  技ごとの動き: ' + '、'.join(f"{m['name']}({m['id']}・技中 {counts[m['id'] + '_attack']} コマ)" for m in moves),
        '- 姿は4つ: ' + ' / '.join(f['name'] for f in FORMS) + '。絵は1組だけで、姿ごとの色の表(forms.json)で塗り分ける',
        f'- sheets/<動き>.png: 色の番号の絵を1行8コマで並べたもの(赤の値 ÷ {K.LABEL_STEP} = 色の番号、透明 = 0。竜王は ÷ 10 なので注意。anim.json の label_step)。番号の意味は sheepkit.py の MATS',
        '  覚醒の姿だけで見える光(体のふちの点滅 32、うしろの光の輪 33・34、星と光の粒 35)も同じ絵に入っていて、通常の色の表では透明になる',
        f'- {ID}_<状態>_<コマ>.png: ほかのボスと同じ名前の絵(通常と、_awakened = 覚醒1)。構え・技中・硬直は「数える」の動き',
        '- anim.json: コマ数・大きさ・速さ・発射位置(origins。待機の最初のコマでの、口・鼻・胸・橙・角の先・前足・日輪などの位置)',
        '- gif/: 確認用(4つの姿の待機)。技ごとの 構え → 技中×3 → 硬直 は _raw/gif/ にできる(git には入れない)', '',
        '作り方: 元絵は無く、3Dモデル(model/sheep3d.js、three.js)を動かして1コマずつドット絵にしている。',
        '描き直すとき: cd model && npm install(最初だけ) → python3 make_sheep.py(形は model/sheep3d.js、動きは model/moves.js、色・ふち・目・光は sheepkit.py と make_sheep.py)']) + '\n')
    if _stage: _stage[0].close()
    return frames, counts

if __name__ == '__main__':
    t = time.time(); frames, counts = export(); print(ID, (FW, FH), len(counts), 'anims', sum(counts.values()), 'frames', round(time.time() - t), 's')
