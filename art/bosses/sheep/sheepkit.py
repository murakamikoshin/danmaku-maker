"""羊王の3Dモデル(model/)を動かして、1コマずつドット絵(色の番号の絵)にする道具。make_sheep.py から使う。
流れ: ヘッドレスの Chromium で model/index.html を開く → three.js が「素材・明るさ・奥行き・部位」の絵を返す → ここで素材ごとに3段の色へ分け、
ふち・重なりの線・目を描き足す。色は番号で持ち、姿ごとの色の表(FORMS)で塗る(竜王と同じ形式)。
要るもの: pip の playwright(Chromium 入り)、model/ で `npm install`(three.js)"""
import base64, json, math, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__)); MODEL = os.path.join(HERE, 'model')
FW, FH = 240, 200

# ---------- 色の番号 ----------
# 素材の番号(model/sheep3d.js の M)→ (明るさのしきい値, 色の番号)。明るい順。最後がいちばん暗い色で、ふち・重なりの線にも使う
WOOL, SKIN, HORN = (1, 2, 3), (4, 5, 6), (7, 8, 9)
MATS = {
    1: ((0.60, 1), (0.40, 2), (0, 3)),          # 毛: 白・うすい影・濃い影
    2: ((0.66, 4), (0.36, 5), (0, 6)),          # 顔・脚(藍)
    3: ((0.70, 7), (0.44, 8), (0, 9)),          # 角(金)
    4: ((0, 10),),                              # 目の光
    5: ((0, 11),),                              # 瞳
    6: ((0.52, 12), (0, 13)),                   # しめ縄の紅
    7: ((0.50, 14), (0, 15)),                   # しめ縄の白
    8: ((0.56, 16), (0, 17)),                   # 橙
    9: ((0.5, 18), (0, 19)),                    # 葉
    10: ((0.62, 20), (0.42, 21), (0, 22)),      # 足元の雲
    11: ((0.8, 23), (0, 24)),                   # 日輪
    12: ((0, 25),),                             # 鼻・耳の内側
    13: ((0, 26),),                             # 口の中
    14: ((0.62, 27), (0, 28)),                  # ひづめ
}
FX1, FX2, FXW = 29, 30, 31                      # 光の効果: 色1・色2・白
AURA_RIM, AURA_A, AURA_B, AURA_P = 32, 33, 34, 35   # 覚醒の姿だけで見える光(通常の色の表では透明)
LABEL_STEP = 6                                   # sheets の赤の値 = 番号 × 6
DARKEST = {m: t[-1][1] for m, t in MATS.items()}
NEXT = {}                                        # 1段暗い色
for m, t in MATS.items():
    ids = [c for _, c in t]
    for a, b in zip(ids, ids[1:] + ids[-1:]): NEXT[a] = b

class Stage:
    """ブラウザの中のモデル。frame(動きの名前, コマ) / custom(姿勢) → (素材, 明るさ, 奥行き, 部位, 目印)"""
    def __init__(self):
        from playwright.sync_api import sync_playwright
        if not os.path.exists(os.path.join(MODEL, 'node_modules', 'three')): raise SystemExit('three.js が無い: cd art/bosses/sheep/model && npm install')
        self.pw = sync_playwright().start()
        self.br = self.pw.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        self.pg = self.br.new_page()
        types = {'.js': 'text/javascript', '.html': 'text/html', '.json': 'application/json'}
        def serve(route):
            p = os.path.normpath(os.path.join(MODEL, route.request.url.split('sheep.local/', 1)[1].split('?')[0]))
            if not p.startswith(MODEL) or not os.path.isfile(p): return route.fulfill(status=404, body='')
            route.fulfill(status=200, body=open(p, 'rb').read(), content_type=types.get(os.path.splitext(p)[1], 'application/octet-stream'))
        self.pg.route('http://sheep.local/**', serve)
        self.pg.on('console', lambda m: print('[js]', m.text) if m.type in ('error', 'warning') and 'GPU stall' not in m.text else None)
        self.pg.on('pageerror', lambda e: print('[js error]', e))
        self.pg.goto('http://sheep.local/index.html'); self.pg.wait_for_function('window.READY === true', timeout=60000)
        self.anims = self.pg.evaluate('SHEEP.anims')
    def _unpack(self, r):
        a = np.frombuffer(base64.b64decode(r['data']), np.uint8).reshape(FH, FW, 4)
        return a[..., 0].copy(), a[..., 1].astype(np.float32) / 255, a[..., 2].astype(np.int16), a[..., 3].copy(), r['mk']
    def frame(self, name, i): return self._unpack(self.pg.evaluate('([n, i]) => SHEEP.frame(n, i)', [name, i]))
    def pose(self, name, i): return self.pg.evaluate('([n, i]) => SHEEP.pose(n, i)', [name, i])
    def custom(self, p): return self._unpack(self.pg.evaluate('p => SHEEP.custom(p)', p))
    def close(self): self.br.close(); self.pw.stop()

def _nb(a, fill=0):
    """上下左右のとなり(はみ出した所は fill)"""
    p = np.pad(a, 1, constant_values=fill)
    return p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]

def pixelize(mat, sh, dep, part, mk, pose=None):
    """素材・明るさ → 色の番号の絵。黒い枠は使わず、ふちと重なりは「その素材のいちばん暗い色」で描く。1ドットだけの違う色は、まわりにそろえる"""
    pose = pose or {}
    lab = np.zeros((FH, FW), np.uint8)
    for m, tones in MATS.items():
        sel = mat == m
        if not sel.any(): continue
        prev = 2.0
        for th, c in tones:
            lab[sel & (sh < prev) & (sh >= th)] = c; prev = th
    op = mat > 0
    # 重なりの線: となりが別の部位で、自分のほうが奥 → 自分を暗くする。同じ部位でも奥行きが大きく違えば1段暗く
    up, dn, lf, rt = _nb(part); dup, ddn, dlf, drt = _nb(dep, 0); oup, odn, olf, ort = _nb(op.astype(np.uint8))
    far = np.zeros_like(op); crease = np.zeros_like(op)
    for pn, dn_, on in ((up, dup, oup), (dn, ddn, odn), (lf, dlf, olf), (rt, drt, ort)):
        far |= op & (on > 0) & (pn != part) & (dep > dn_ + 1)
        crease |= op & (on > 0) & (pn == part) & (dep > dn_ + 5)
    line_ok = np.isin(mat, (1, 2, 3, 6, 7, 8, 10, 14))
    for m in MATS:
        lab[far & line_ok & (mat == m)] = DARKEST[m]
    cr = crease & np.isin(mat, (1, 10))
    lab[cr] = np.vectorize(lambda c: NEXT.get(c, c), otypes=[np.uint8])(lab[cr]) if cr.any() else lab[cr]
    # ふち: 外が透明のドットは1段暗く。ただし光の当たる側(上・左が透明)の毛は白いまま残す
    edge_dark = op & ((odn == 0) | (ort == 0))
    edge_lit = op & ((oup == 0) | (olf == 0)) & ~edge_dark
    e = edge_dark & np.isin(mat, (1, 2, 3, 10, 14, 6, 8))
    if e.any(): lab[e] = np.vectorize(lambda c: NEXT.get(c, c), otypes=[np.uint8])(lab[e])
    e2 = edge_lit & np.isin(mat, (2, 3, 14))
    if e2.any(): lab[e2] = np.vectorize(lambda c: NEXT.get(c, c), otypes=[np.uint8])(lab[e2])
    lab = despeckle(lab, keep=(10, 11, 25))
    lab = fill_notches(lab)
    draw_eyes(lab, mat, mk, pose)
    return lab

def notches(lab):
    """透明な切れ込み: 上下か左右を色にはさまれた透明なドット(日輪の細い線のとなりは数えない)"""
    up, dn, lf, rt = _nb(lab); solid = lambda a: (a > 0) & (a != 23) & (a != 24) & (a < 29)
    return (lab == 0) & ((solid(up) & solid(dn)) | (solid(lf) & solid(rt)))
def fill_notches(lab):
    """1ドットの透明な切れ込みを、となりの色で埋める(動かしたときに、すき間の線がちらつかないように)"""
    for _ in range(2):
        m = notches(lab)
        if not m.any(): break
        up, dn, lf, rt = _nb(lab); out = lab.copy()
        v = m & (up > 0) & (dn > 0) & (up < 29) & (up != 23) & (up != 24); out[v] = dn[v]
        h = m & ~v; out[h] = rt[h]
        lab = out
    return lab

def despeckle(lab, keep=()):
    """上下左右のどれとも違う色の1ドットを、まわりでいちばん多い色にそろえる(透明の中の1ドットは消す)"""
    for _ in range(2):
        up, dn, lf, rt = _nb(lab, 255)
        lone = (lab != up) & (lab != dn) & (lab != lf) & (lab != rt) & ~np.isin(lab, keep)
        ys, xs = np.nonzero(lone)
        if not len(ys): break
        out = lab.copy()
        for y, x in zip(ys, xs):
            nb = [lab[y + dy, x + dx] for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)) if 0 <= y + dy < FH and 0 <= x + dx < FW]
            if lab[y, x] and nb.count(0) >= 3: out[y, x] = 0; continue
            if not lab[y, x] and nb.count(0) >= 1: continue           # 透明の1ドット(すき間)は、まわりが全部色のときだけ埋める
            nz = [c for c in nb if c] or [0]
            out[y, x] = max(set(nz), key=nz.count)
        lab = out
    return lab

def draw_eyes(lab, mat, mk, pose):
    """目をドットで描く: 金に光る横長の目(幅5・高さ3)に、羊らしい横一文字の瞳。顔がこちらを向いている間だけ。まばたきは線1本"""
    fwd = mk['headFwd']
    if fwd[2] < 0.25: return
    blink = pose.get('blink', 0); wide = pose.get('eyeWide', 0); glare = pose.get('glare', 0)
    for k in ('eyeR', 'eyeL'):
        x, y, _ = mk[k]; xi, yi = int(round(x)), int(round(y))
        if not (3 <= xi < FW - 3 and 3 <= yi < FH - 3): continue
        if not (mat[yi - 2:yi + 3, xi - 3:xi + 4] == 4).any() and not (mat[yi - 2:yi + 3, xi - 3:xi + 4] == 5).any(): continue    # 何かに隠れている
        side = 1 if k == 'eyeR' else -1          # eyeR = 画面の右側の目
        if fwd[0] * side < -0.42: continue       # 横を向いたときの、向こう側の目は描かない
        # まず、モデルの目(4・5)を顔の色に戻す
        box = (slice(yi - 3, yi + 4), slice(xi - 4, xi + 5)); sub = lab[box]; msub = mat[box]
        sub[(msub == 4) | (msub == 5)] = 5
        if blink > 0.5:
            lab[yi, xi - 2:xi + 3] = 6; continue
        # 絵: G=光る目 W=目の中の光 P=横長の瞳 L=まぶたの影。eyeR(画面の右の目)の形で、左が顔の内側。eyeL は左右を裏返す。半分とじた、つり目
        pat = ["LLLLLL.", "GGWGGGG", "GPPPGGG", ".GGGGG."]
        if wide > 0.5: pat = [".GGGGG.", "GGWGGGG", "GPPPPGG", "GGGGGGG", ".GGGGG."]
        if glare > 0.5: pat = ["LLL....", "LLLGGG.", "GPPPGGG", ".GGGGG."]
        code = {'G': 10, 'P': 11, 'L': 6, 'W': FXW}
        for j, row in enumerate(pat):
            for i, ch in enumerate(row if side > 0 else row[::-1]):
                if ch != '.': lab[yi - (len(pat) // 2) + j, xi - 3 + i] = code[ch]

# ---------- 姿ごとの色の表 ----------
def _f(id, name, c, fx, aura=None):
    d = dict(c); d.update({FX1: fx[0], FX2: fx[1], FXW: (255, 255, 255)})
    if aura: d.update({AURA_RIM: aura[0], AURA_A: aura[1], AURA_B: aura[2], AURA_P: aura[3]})
    return dict(id=id, name=name, colors=d)
FORMS = [
 _f('normal', '通常', {1: (255, 250, 244), 2: (240, 214, 220), 3: (205, 164, 190), 4: (92, 96, 158), 5: (58, 56, 112), 6: (34, 30, 70), 7: (255, 226, 130), 8: (236, 172, 58), 9: (170, 104, 34),
     10: (255, 214, 64), 11: (40, 22, 40), 12: (232, 56, 64), 13: (158, 26, 50), 14: (255, 250, 244), 15: (240, 214, 220), 16: (255, 158, 48), 17: (214, 96, 28), 18: (86, 178, 96), 19: (40, 112, 78),
     20: (196, 206, 255), 21: (146, 152, 232), 22: (98, 96, 184), 23: (255, 232, 150), 24: (226, 160, 62), 25: (236, 140, 150), 26: (120, 24, 44), 27: (255, 226, 130), 28: (196, 128, 40)},
    ((255, 190, 70), (255, 240, 170))),
]
def palette(form):
    pal = np.zeros((256, 4), np.uint8)
    for k, c in form['colors'].items(): pal[int(k)] = tuple(c) + (255,)
    return pal
def rgba(lab, pal): return Image.fromarray(pal[lab], 'RGBA')
BG = (16, 12, 28)
def preview(labs, pal, K=3, cols=8, bg=BG):
    rows = (len(labs) + cols - 1) // cols; im = Image.new('RGBA', (cols * FW, rows * FH), bg + (255,))
    for k, lab in enumerate(labs): im.alpha_composite(rgba(lab, pal), ((k % cols) * FW, (k // cols) * FH))
    return im.resize((im.width * K, im.height * K), Image.NEAREST).convert('RGB')
