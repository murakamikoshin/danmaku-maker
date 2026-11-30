#!/bin/bash
# 使い方: tools/store_preview/build.sh [言語...]          iPhone 用(1290×2796)。言語を省くと10言語ぜんぶ
#         DEV=ipad tools/store_preview/build.sh [言語...]  iPad 用(2048×2732)
# 各言語の、再現した3画面(エディタ・世界のステージ・プレイ)を書き出し、それを使ってストア画像5枚を作って
# docs/store_screenshots/v2/iphone/ か ipad/ に置く。先に prepare.py を1回動かしておく。
cd "$(dirname "$0")"; mkdir -p play/out shots/out
DEV=${DEV:-iphone}
if [ "$DEV" = ipad ]; then PW=1024; PH=1366; PS=2; CW=2048; CH=2732; SUF=_ipad; else PW=430; PH=932; PS=3; CW=1290; CH=2796; SUF=; fi
OUT=../../docs/store_screenshots/v2/$DEV; mkdir -p "$OUT"
CHROME=${CHROME:-$(command -v google-chrome || command -v chromium || echo "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")}
run() { "$CHROME" --headless=new --no-sandbox --disable-gpu --hide-scrollbars --allow-file-access-from-files --virtual-time-budget=7000 "$@" >/dev/null 2>&1; }
NAMES=(x key make world play boss)
for L in ${@:-ja en es de fr pt-BR ru ko zh-Hans zh-Hant}; do
  (cd play
   run --force-device-scale-factor=$PS --window-size=$PW,$PH --screenshot="out/editor${SUF}_$L.png" "file://$PWD/editor.html?lang=$L&dev=$DEV"
   run --force-device-scale-factor=$PS --window-size=$PW,$PH --screenshot="out/world${SUF}_$L.png" "file://$PWD/world.html?lang=$L&dev=$DEV"
   run --force-device-scale-factor=1 --window-size=$CW,$CH --screenshot="out/play${SUF}_$L.png" "file://$PWD/play.html?f=o31_19.5.js&lang=$L&dev=$DEV")
  for p in 1 2 3 4 5; do
    (cd shots && run --force-device-scale-factor=1 --window-size=$CW,$CH --screenshot="out/${DEV}_${L}_0$p.png" "file://$PWD/store.html?p=$p&lang=$L&dev=$DEV")
    cp "shots/out/${DEV}_${L}_0$p.png" "$OUT/${L}_0${p}_${NAMES[$p]}.png"
  done
  echo "done $DEV $L"
done
