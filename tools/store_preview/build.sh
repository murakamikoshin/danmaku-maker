#!/bin/bash
# 使い方: tools/store_preview/build.sh [言語...]   (省くと10言語ぜんぶ)
# 各言語の、再現した3画面(エディタ・世界のステージ・プレイ)を書き出し、それを使ってストア画像5枚を作って
# docs/store_screenshots/v2/iphone/ に置く(1290×2796)。先に prepare.py を1回動かしておく。
cd "$(dirname "$0")"; mkdir -p play/out shots/out
OUT=../../docs/store_screenshots/v2/iphone; mkdir -p "$OUT"
CHROME=${CHROME:-$(command -v google-chrome || command -v chromium || echo "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")}
run() { "$CHROME" --headless=new --no-sandbox --disable-gpu --hide-scrollbars --allow-file-access-from-files --virtual-time-budget=7000 "$@" >/dev/null 2>&1; }
NAMES=(x key make world play boss)
for L in ${@:-ja en es de fr pt-BR ru ko zh-Hans zh-Hant}; do
  (cd play
   run --force-device-scale-factor=3 --window-size=430,932 --screenshot="out/editor_$L.png" "file://$PWD/editor.html?lang=$L"
   run --force-device-scale-factor=3 --window-size=430,932 --screenshot="out/world_$L.png" "file://$PWD/world.html?lang=$L"
   run --force-device-scale-factor=1 --window-size=1290,2796 --screenshot="out/play_$L.png" "file://$PWD/play.html?f=o31_19.5.js&lang=$L")
  for p in 1 2 3 4 5; do
    (cd shots && run --force-device-scale-factor=1 --window-size=1290,2796 --screenshot="out/${L}_0$p.png" "file://$PWD/store.html?p=$p&lang=$L")
    cp "shots/out/${L}_0$p.png" "$OUT/${L}_0${p}_${NAMES[$p]}.png"
  done
  echo "done $L"
done
