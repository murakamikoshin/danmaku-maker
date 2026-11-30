#!/usr/bin/env python3
"""画面文言(Localizable / InfoPlist)の多言語チェック。
- 全言語がすべてのキーを持つ
- 書式指定子(%@ %lld %d …)が英語と一致する
- 日本語以外の言語に、ひらがな・カタカナが混ざっていない(中国語は漢字OK、韓国語はハングルのみ、など)
- Swift のコードが使うキーが、String Catalog に全部ある(ないと、画面にキーの名前がそのまま出る)
- 補間の入ったキーを LocalizedStringKey として使っていない(キーが「….%@」になって、訳が引けない)
使い方: python3 tools/check_localizations.py  (問題があれば終了コード1)"""
import json, re, sys, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
kana = re.compile('[぀-ゟ゠-ヺー-ヿｦ-ﾟ]')   # 中点「・」は、区切りの記号として使うので除く
han = re.compile('[一-鿿]')
hangul = re.compile('[가-힯]')
cyr = re.compile('[Ѐ-ӿ]')
ph = re.compile(r'%(?:\d+\$)?(?:l+|)[@dsfx]|%%')
bad = 0
for name in ("Localizable", "InfoPlist"):
    d = json.loads((root / f"DanmakuApp/{name}.xcstrings").read_text())
    langs = {l for v in d["strings"].values() for l in v["localizations"]}
    print(name, sorted(langs))
    for key, v in d["strings"].items():
        loc = v["localizations"]
        en = loc["en"]["stringUnit"]["value"]
        for lang in langs:
            if lang not in loc:
                print(f"  MISSING {lang} {key}"); bad += 1; continue
            t = loc[lang]["stringUnit"]["value"]
            if lang == "ja":
                continue
            if sorted(ph.findall(t)) != sorted(ph.findall(en)):
                print(f"  PLACEHOLDER {lang} {key}: {t!r}"); bad += 1
            if kana.search(t):
                print(f"  KANA {lang} {key}: {t}"); bad += 1
            if lang not in ("zh-Hans", "zh-Hant") and han.search(t):
                print(f"  HAN {lang} {key}: {t}"); bad += 1
            if lang != "ko" and hangul.search(t):
                print(f"  HANGUL {lang} {key}: {t}"); bad += 1
            if lang != "ru" and cyr.search(t):
                print(f"  CYRILLIC {lang} {key}: {t}"); bad += 1
# ---- コードとキーの突き合わせ(1.5.2 から。賞品の画面に「season.prizes.special.holly」がそのまま出たことの再発防止)
keys = set(json.loads((root / "DanmakuApp/Localizable.xcstrings").read_text())["strings"])
UI = r"(?:Text|Label|Button|Toggle|Picker|Section|Menu|Link|TextField|SecureField|NavigationLink|LabeledContent|GameActionButton|LocalizedStringKey|LocalizedStringResource|navigationTitle|alert|confirmationDialog|gameDialog|accessibilityLabel|accessibilityHint)"
DOTTED = r"[a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9_\-]+)+"
def line_of(src, i): return src.count("\n", 0, i) + 1
def prefix_known(p): return any(k.startswith(p) for k in keys)
for f in sorted((root / "DanmakuApp").rglob("*.swift")):
    raw = f.read_text(encoding="utf-8")
    src = re.sub(r"(?m)^\s*//.*$", lambda m: " " * len(m.group(0)), raw)   # コメントの行は見ない(位置は変えない)
    rel = f.relative_to(root)
    # 1) LocalizedStringKey になる場所に「"a.b.\\(x)"」を書いていないか(三項演算子・?? の中も)
    for m in re.finditer(r"\b" + UI + r"\(\s*(?!verbatim)(?:[^\"\n(){}]*[?:]\s*)?\"((?:[a-z][A-Za-z0-9]*\.)(?:[A-Za-z0-9_]+\.)*)\\\(", src):
        print(f"  INTERPOLATED KEY {rel}:{line_of(src, m.start())} {m.group(0)}…  → L(\"{m.group(1)}\" + x) と書く"); bad += 1
    for m in re.finditer(r"LocalizedStringKey\??\s*=\s*\"[a-z][A-Za-z0-9.]*\.\\\(", src):
        print(f"  INTERPOLATED KEY {rel}:{line_of(src, m.start())} {m.group(0)}"); bad += 1
    # 2) そのまま書いたキーが、全部あるか
    for m in re.finditer(r"\b(?:" + UI + r"|L)\(\s*\"(" + DOTTED + r")\"", src):
        if m.group(1) not in keys:
            print(f"  UNKNOWN KEY {rel}:{line_of(src, m.start())} {m.group(1)}"); bad += 1
    # 3) 組み立てるキー L("a.b.\\(x)")・L("a.b." + x) は、同じ始まりのキーがあるか
    for m in re.finditer(r"\bL\(\s*\"([a-z][A-Za-z0-9]*\.[A-Za-z0-9_.]*)(?:\\\(|\"\s*\+)", src):
        if not prefix_known(m.group(1)):
            print(f"  UNKNOWN PREFIX {rel}:{line_of(src, m.start())} {m.group(1)}…"); bad += 1
# 4) 月間ランキングの賞品: 自機の色(月ごとの限定色)と機種の名前・お知らせの文が、全部あるか
ship = (root / "DanmakuApp/Game/ShipSkin.swift").read_text(encoding="utf-8")
def swift_list(name): return re.findall(r'"([^"]+)"', re.search(r"static let " + name + r"[^=]*= \[([^\]]*)\]", ship).group(1))
monthly = re.search(r"static let monthlyRewardColor[^=]*= \[([^\]]*)\]", ship).group(1)
special = sorted(set(re.findall(r':\s*"([^"]+)"', monthly)))
need = [f"ship.color.{c}" for c in swift_list("colors") + special] + [f"ship.model.{m}" for m in set(swift_list("models") + swift_list("rewardModels"))]
for c in special: need += [f"season.prizes.special.{c}", f"season.prizes.footer.{c}", f"season.prize.ships.{c}"]
titles = (root / "DanmakuApp/Titles.swift").read_text(encoding="utf-8")
def title_list(name): return re.findall(r'"([^"]+)"', re.search(r"static let " + name + r"[^=]*= \[([^\]]*)\]", titles).group(1))
need += [f"title.{t}" for t in title_list("scoreIDs") + title_list("inviteIDs")] + [f"title.m.{t}" for t in title_list("monthKinds")]
for k in need:
    if k not in keys: print("  MISSING PRIZE NAME", k); bad += 1
print("問題:", bad)
sys.exit(1 if bad else 0)
