#!/usr/bin/env python3
"""ストア画像づくりに使うデータを、アプリのソースから作り直す。
  python3 tools/store_preview/prepare.py
作るもの: assets/(ボスの絵の1コマ)、play/strings.js・strings_ed.js・bulletart.js・stage_names.js、shots/l10n.js
要るもの: Python 3 と Pillow・numpy
"""
import json, os, re
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
B = os.path.join(ROOT, 'DanmakuApp/Resources/Bosses/')
A = os.path.join(HERE, 'assets/')
os.makedirs(A, exist_ok=True)

# ── ボスの絵(待機の1コマ目)。堕天使だけ、覚醒した姿も
for name, w in [('fallen_angel', 136), ('kitsune', 112), ('ice', 112), ('reaper', 112), ('witch', 112), ('hire', 112)]:
    Image.open(B + name + '_idle_sheet.png').convert('RGBA').crop((0, 0, w, 112)).save(A + name + '.png')
Image.open(B + 'fallen_angel_awakened_idle_sheet.png').convert('RGBA').crop((0, 0, 136, 112)).save(A + 'fallen_angel_aw.png')

# ── 竜王: 色の番号の絵(赤の値 ÷ 10 = 番号)を、通常の姿の色で塗る(アプリの DragonArt と同じ)
forms = json.load(open(B + 'Dragon/dragon_forms.json'))['forms']
def dragon(anim, frame, out):
    im = np.array(Image.open(B + f'Dragon/dragonsheet_{anim}.png').convert('RGBA'))
    idx = (im[..., 0].astype(int) + 5) // 10
    pal = np.zeros((256, 4), np.uint8)
    for k, c in forms[0]['colors'].items(): pal[int(k)] = [c[0], c[1], c[2], 255]
    rgba = pal[idx]; rgba[im[..., 3] == 0] = 0
    x, y = (frame % 8) * 240, (frame // 8) * 200
    Image.fromarray(rgba, 'RGBA').crop((x, y, x + 240, y + 200)).save(A + out)
dragon('roar_attack', 6, 'dragon_roar.png')
dragon('idle', 0, 'dragon_f0.png')

# ── 画面の文言(アプリの翻訳データそのまま)
cat = json.load(open(os.path.join(ROOT, 'DanmakuApp/Localizable.xcstrings'), encoding='utf-8'))['strings']
S = {}
for k, v in cat.items():
    for lang, loc in v.get('localizations', {}).items():
        if 'stringUnit' in loc: S.setdefault(lang, {})[k] = loc['stringUnit']['value']
def dump(path, var, keys):
    open(os.path.join(HERE, path), 'w', encoding='utf-8').write(
        f'window.{var}=' + json.dumps({l: {k: v.get(k) for k in keys} for l, v in S.items()}, ensure_ascii=False) + ';')
dump('play/strings.js', 'STR', ['play.hint', 'app.title', 'home.search.prompt', 'home.tab.samples', 'home.tab.mine', 'home.tab.world',
     'world.filter.toggle', 'world.sort.title', 'world.sort.popular', 'world.sort.new', 'world.sort.hard', 'world.sort.trending', 'world.clearrate',
     'detail.survive', 'detail.boss', 'detail.boss.unlimited', 'detail.sequence', 'detail.damage', 'detail.life.hp', 'detail.life.lives',
     'badge.survive', 'badge.boss', 'badge.sequence', 'badge.damage', 'tab.play', 'tab.swipe', 'tab.shop', 'tab.settings',
     'editor.mode.survive', 'editor.mode.boss', 'world.preview.spoiler'])
dump('play/strings_ed.js', 'STRE', ['editor.title', 'editor.revert', 'editor.autosaved', 'editor.emitter', 'editor.pattern', 'editor.color.label',
     'editor.shape.label', 'editor.shape.auto', 'editor.shape.hook', 'editor.shape.round', 'editor.shape.bar', 'editor.x', 'editor.y',
     'editor.interval', 'editor.count', 'editor.speed', 'editor.rotate', 'editor.mirror', 'editor.size', 'editor.reset.one', 'pattern.ring'])

# ── ボス専用の弾のドット絵(BulletArtData.swift から)
src = open(os.path.join(ROOT, 'DanmakuApp/Game/BulletArtData.swift'), encoding='utf-8').read()
def clean(t): return re.sub(r',\s*\]', ']', re.sub(r'//[^\n]*', '', t))
mi, pi = src.index('static let maps'), src.index('static let palettes')
maps = src[src.index('= [', mi) + 2:pi]; maps = json.loads(clean(maps[:maps.rindex(']') + 1]))
pals = src[src.index('= [', pi) + 2:]; pals = clean(pals[:pals.rindex(']') + 1]).replace('[:]', '{}')
pals = json.loads(re.sub(r'\[\s*("[^"]":\s*"[^"]*"(?:\s*,\s*"[^"]":\s*"[^"]*")*)\s*\]', r'{\1}', pals))
open(os.path.join(HERE, 'play/bulletart.js'), 'w').write('window.BART=' + json.dumps({'maps': maps, 'pals': pals}) + ';')

# ── 公式ステージの名前(言語ごと)
off = json.load(open(os.path.join(ROOT, 'DanmakuApp/Resources/official_stages.json'), encoding='utf-8'))
i18n = json.load(open(os.path.join(ROOT, 'DanmakuApp/Resources/official_stages_i18n.json'), encoding='utf-8'))
names = {}
for s in off:
    names[s['id']] = dict(s['name'])
    for lang, v in (i18n.get(s['id']) or {}).items(): names[s['id']][lang] = v.get('name')
open(os.path.join(HERE, 'play/stage_names.js'), 'w', encoding='utf-8').write('window.SNAMES=' + json.dumps(names, ensure_ascii=False) + ';')

# ── 見出しの文言(shots/copy.json。手で直すのはここ)と、アプリ名・ボス名
copy = json.load(open(os.path.join(HERE, 'shots/copy.json'), encoding='utf-8'))
app = {'boss': {l: {str(n): S[l].get(f'enemy.boss.{n}') for n in range(5, 15)} for l in S}, 'title': {l: S[l].get('app.title') for l in S}}
open(os.path.join(HERE, 'shots/l10n.js'), 'w', encoding='utf-8').write(
    'window.COPY=' + json.dumps(copy, ensure_ascii=False) + ';window.APP=' + json.dumps(app, ensure_ascii=False) + ';')
print('ok')
