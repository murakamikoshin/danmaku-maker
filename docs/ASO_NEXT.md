# 次の版に入れる App Store の名前・サブタイトル・キーワード(ASO)

2026-12-01 に Koshin が A 案を承認。**1.5.4 で App Store Connect に入れ済み**(2026-12-03 に読み戻して10言語とも一致を確認)。
次の版(1.5.5)では、英語のキーワードだけ shmup → ship に替える(`node ~/.local/playwright/asc155_aso.mjs --save`。引数なしなら違いを見るだけ)。根拠はこの文書の下。
ホーム画面の名前(CFBundleDisplayName)は変えない。日本語と英語以外は、話せる人の確認がまだ。

## ja
- 名前(19): `弾幕メーカー - 作れるシューティング`
- サブタイトル(21): `弾幕STGを作って投稿・対戦できる避けゲー`
- キーワード(98): `ゲーム制作,ゲーム作り,ゲーム作成,ステージ作成,自作,エディタ,クリエイター,縦スクロール,シューター,2D,レトロ,ドット絵,死にゲー,鬼畜,高難易度,激ムズ,神回避,弾避け,反射神経,ボス戦`

## en-US
- 名前(26): `Danmaku Maker: Bullet Hell`
- サブタイトル(26): `Build, beat & share shmups`
- キーワード(97): `shooter,dodge,editor,creator,builder,hardest,impossible,boss,rush,arcade,retro,pixel,pvp,stg,ship`

## ko
- 名前(18): `탄막 메이커 - 슈팅 게임 만들기`
- サブタイトル(22): `탄막 STG 만들고 공유하는 피하기 게임`
- キーワード(72): `닷지,총알피하기,제작,에디터,맵에디터,보스,비행기,종스크롤,레트로,도트,고난이도,어려운,극악,아케이드,반사신경,인디,대전,스테이지`

## zh-Hans
- 名前(14): `弹幕制造器 - 自制射击游戏`
- サブタイトル(17): `制作弹幕STG关卡,分享挑战全世界`
- キーワード(58): `飞机大战,躲避,关卡编辑,编辑器,创作,BOSS,街机,像素,复古,高难度,硬核,反应,竖版,自定义,独立游戏,对战`

## zh-Hant
- 名前(14): `彈幕製造器 - 自製射擊遊戲`
- サブタイトル(17): `製作彈幕STG關卡,分享挑戰全世界`
- キーワード(55): `飛機,閃避,關卡編輯,編輯器,創作,BOSS,街機,像素,復古,高難度,硬派,反應,縱向,自訂,獨立遊戲,對戰`

## es-ES
- 名前(26): `Danmaku Maker: Bullet Hell`
- サブタイトル(26): `Crea y comparte tus shmups`
- キーワード(94): `disparos,esquivar,editor,niveles,crear,jefe,difícil,imposible,arcade,retro,pixel,naves,stg,pvp`

## de-DE
- 名前(26): `Danmaku Maker: Bullet Hell`
- サブタイトル(28): `Baue und teile eigene Shmups`
- キーワード(90): `ausweichen,editor,level,erstellen,boss,schwer,unmöglich,arcade,retro,pixel,shooter,stg,pvp`

## fr-FR
- 名前(26): `Danmaku Maker: Bullet Hell`
- サブタイトル(28): `Créez et partagez vos shmups`
- キーワード(95): `tir,esquive,éditeur,niveaux,créer,boss,difficile,impossible,arcade,rétro,pixel,vaisseau,stg,pvp`

## pt-BR
- 名前(26): `Danmaku Maker: Bullet Hell`
- サブタイトル(30): `Crie e compartilhe seus shmups`
- キーワード(88): `tiro,desviar,editor,fases,criar,chefe,difícil,impossível,arcade,retrô,pixel,nave,stg,pvp`

## ru
- 名前(26): `Danmaku Maker: Bullet Hell`
- サブタイトル(25): `Создавай и делись шмапами`
- キーワード(100): `данмаку,шутер,стрелялка,уворачиваться,редактор,уровни,создание,босс,сложная,аркада,ретро,пиксель,stg`

## 変えるときの決まり
- 名前・サブタイトル・カテゴリ(アクション/カジュアル)と同じ言葉をキーワードに入れない。「ゲーム」「無料」などの一般語・価格も入れない
- 名前・サブタイトルにある言葉の複数形・単数形も入れない(英語の shmup はサブタイトルの shmups と重なるので外した。2026-12-03)
- 他社の名前(東方・マリオメーカー・ツクールなど)は入れない(審査ガイドライン 2.3.7)
- 「バレットヘル」は日本語では使わない(日本で馴染みがない。Koshin の指摘)
- 日本のストアは英語(アメリカ)の欄も検索の対象

## 根拠(2026-10-31〜11-29)
- 検索: 表示 19,862 → ダウンロード 262。他のアプリから: 表示 7,166 → 1,064
- 公開検索 API の目安の順位(日本): 弾幕 2、弾幕ゲーム 2、避けゲー 3、ゲーム制作 4、ステージ作成 5、ゲームを作る 10、弾幕stg 45、シューティング・STG・弾幕シューティングは圏外
- 海外: アメリカ 812 → 30、韓国 301 → 21。海外の評価は確認した4か国とも 0 件

## 画像
- 英語などの3枚目(みんなのステージ)に日本語のステージ名が写っている。日本語以外は、順番を 02 → 04 → 05 → 01 → 03 にするか、3枚目を作り直す(元データは別の作業場。ブランチ store-preview-v2)
- A/B テスト: 1枚目を「弾幕は、自分で作れる。」に替えて比べる

## 公開後
- 2〜4週間後に同じ言葉で順位を測り直す(前の数字と比べる)
