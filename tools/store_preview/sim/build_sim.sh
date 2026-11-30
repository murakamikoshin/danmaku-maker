#!/bin/bash
# アプリと同じゲーム計算(サーバーの firebase/functions/src/fullsim.ts)を、ここで動かせる1ファイルにまとめる。
# 画面を描くのに要る値(ボスの位置・HP・段階など)を読めるように、取り出し口だけ足す。計算は変えない。
set -e
cd "$(dirname "$0")"
rm -rf .src && cp -r ../../../firebase/functions/src .src
python3 - <<'PY'
p='.src/fullsim.ts'; s=open(p,encoding='utf-8').read()
a="    get tick() { return tick; },\n    get outcome() { return outcome; },"
assert a in s, 'fullsim.ts の形が変わった。取り出し口を足す場所を直す'
s=s.replace(a,a+"\n    get t() { return t; }, get waveT() { return t - waveStart; }, get hp() { return hp; }, get phase() { return phase; }, get shots() { return shots; }, get bossPos() { return spec().boss ? bossBaseOf(spec()) : null; }, get specNow() { return spec(); },")
open(p,'w',encoding='utf-8').write(s)
PY
npx --yes esbuild .src/fullsim.ts --bundle --platform=node --format=cjs --outfile=fullsim.cjs
