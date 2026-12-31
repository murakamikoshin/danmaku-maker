# 1.8.0(2026-12-30。ブランチ newyear-180): 2027年・未年のお正月の期間限定ボス「羊王」
- **審査へ提出済み(2026-12-31 0時すぎ)**: 1.8.0 **ビルド141**、配信は自動(AFTER_APPROVAL)。商品 `boss.sheep` も審査待ち。1.7.4(ビルド140)は配信していないので、その中身(「もっと細かく設定する」・棒の向きの直し)は 1.8.0 に入っている。新機能の文にも書いた。
- **サーバーは本番に反映済み(2026-12-31 17:30ごろ)**: functions 47個を newyear-180(1aafab6)で更新(作成0・削除0。環境変数6個とシークレット2個は前と同じ値のまま)。Remote Config は版 28(`newyear_sale_2027` と `newyear_boss_on_sale` を足しただけ。`update_latest_version` は本番の 1.7.3 のまま)。RevenueCat に `boss.sheep`(Sheep King Boss・Non-consumable)を登録済み。
- この反映は Claude の作業場から `firebase login --no-localhost`(ログイン画面だけ Koshin の Mac の Chrome)でやった。環境変数は Mac の `.env.danmaku-maker` ではなく、**本番の関数に入っている値をそのまま写して**使った(作業後に消した)。Mac の `.env.danmaku-maker` と本番が同じかは見ていない。
- 羊王 = `BossCharacter.sheep`(番号 15)。竜王と同じ大物(技10個・姿4つ。`isGiant`)。商品 `boss.sheep` **¥800**(Koshin の決定)。無料チケットではもらえない。販売は公開日〜**2027-02-14 17:00**(日本時間)。細かい決まりは `docs/SEASONAL_BOSS.md` の「2体目: 羊王」。
- 計算: `DanmakuCore/Sources/DanmakuCore/Sheep.swift`(竜王と同じ、60回/秒の状態機械)。サーバーの写しは `firebase/functions/src/sheep.ts` と `sheepstate.ts`。**片方を直したら、もう片方も同じに直す**(1行ずつ対応させてある)。`contentLevel` は 17。
- 絵と演出: `DanmakuApp/Game/SheepLayer.swift`(試射場 `art/bosses/patterns/template.html` の「羊王の演出」の移植)。絵は `DanmakuApp/Resources/Bosses/Sheep/`。元は swipe-mode-spec ブランチの `art/bosses/sheep/`。
- 当たったときの白い光は、羊王だけ弱い(`DragonArt.softFlashShader`)。竜王と同じ真っ白だと、撃っている間ずっと白い影に見えた。
- 文言は `tools/add_newyear_strings.py`(10言語。何度流しても同じ)。
- 画面の確認: シミュレーターで撮る仕組み(`sheep-shots.yml`)を使った。**作業ブランチに新しいワークフローがあると、Core tests が照合データを push できない**(権限で断られる)ので消した。また使うときは `git show 5225d70:.github/workflows/sheep-shots.yml`。起動引数 `-demo170 <100 + 技×4 + 姿>` で技ごとの見本、`-season-only newyear` でお正月だけ販売中。
- `tools/gen_bullet_art.mjs` は**流さない**(古くて、手で足した針・ノエル・羊王の弾の絵が消える)。羊王の弾14種は `BulletArtData.swift` に手で足してある。
- 確かめたこと: Swift のテスト 613本 0失敗(手元)。サーバーの計算は、配信中の版の照合データ 6,487件と全部一致。羊王の照合 576件(技10×姿4×撃ち方・動き方)は Swift とサーバーで全部一致。
- 照合データは Mac の Core tests(run 13)で作り直して取り込み済み: 7,200件(羊王 720件を足した)。途中に羊王の件が入って乱数の種がずれるので、後ろの件は入力が変わる(計算が変わったわけではない。入力が同じ 3,996件は、前回と結果が同じ)。
- GitHub の Mac は、同時に1つしか取れないことがある(2つ目は15分待って取り消される)。順番に流す。
- 次に functions を出すときの順番(覚え書き): 関数 → Remote Config。ひな形の `update_latest_version` は、出す前に必ず本番の値に合わせる(サーバーが自動で書き換えるので、ひな形は古くなる)。

# 1.7.4(2026-12-27。ブランチ requests-174。未プッシュ・未ビルド): 「かんたん」の発射台カードの一番下に「もっと細かく設定する」(押すと「くわしく」に切り替わる)。弾幕作成モードで描いた軌道の弾は vx, vy が 0 のままなので、棒の形・回すじぶんの画像の向きを `Bullet.heading`(軌道から出す)で決める。見た目だけで、サーバーの計算は変えていない

# 1.7.3(2026-12-25): 通知の許可の前に、何が届くか(限定キャラ・セール・イベント/毎日のごほうび/反応)を見せて聞く画面。「受け取る」→ OS で許可した人は全種類オン。もう許可している人にも、起動時に1回だけ聞く(勝手にオンにしない。Apple の規定 4.5.4)。サーバーの宣伝の通知は events がオンの端末だけに送る。notifyNoelOnce(12/25 19:00 に1回)は、済んだら消してよい
# 1.7.2(2026-12-24): 覚醒する段階に付けた名前・必殺技の名前が出なかったのを直した(覚醒の演出のあとに出す。見た目だけ)。1.7.1(ビルド135)は配信済み
# 1.7.1(2026-12-23): ショップで、まだ売り出せない商品(審査待ちなど)は「…」ではなく「準備中」と出す。自動リリースで提出
# 1.7.1 に追加(2026-12-24。要望「動く時と動かない時の違いが分からない」): 世界のステージの一覧は、静止画をやめて、映っている行のプレビューを全部動かす(毎秒20回・頭出しは裏・別の画面やタブを見ている間は止める)。ビルド134は差し替え

# 1.7.0 の状態(2026-12-23。ブランチ requests-170)

- 審査へ提出済み: **ビルド133**、配信は自動(AFTER_APPROVAL。2026-12-23 に Koshin の指示で手動から変更)。商品4つ(patternpack5 ¥600・bulletfx ¥500・carrier ¥500・imagemotion ¥500)も提出済み。
- ビルド130は一度審査に通ったが、総点検で不具合が見つかったので、配信せずに取り下げて133に差し替えた。`tools/asc_submit.mjs` は、審査待ちの版も、配信ボタン待ちの版も差し替えられる。
- 130 → 133 で直したもの: 回転する弾が途中で逆に回る / 瞬間移動した弾の尾が画面を横切る / 攻撃・移動の画像だけ選ぶと表示されない / 弾幕作成モードで押しただけで線が消える・画面の端から送ると線が曲がる / 連戦のエディタで下へ送ると上へ戻される(LazyVStack の高さの見積もりが原因。発射台が合計12個までの連戦は VStack にした。13個以上は LazyVStack のままなので、まだ起きうる)。
- 配信中の版(1.6.4)の照合データ 5,916 件は、新しい計算でも全部同じ結果になる(前からある弾幕は変わっていない)。
- 2026-12-23 に済ませた: Firebase functions のデプロイ(46個。本番の環境変数は `firebase functions:list --json` から控えて `.env.danmaku-maker` を作り直した) / RevenueCat に商品4つを登録。審査に通るとそのまま配信される。
- 商品の登録は、ブラウザなしでできる: `ci/asc_iaps_request.json` を変えて push(`tools/asc_api_iaps.mjs`)。
- 絵だけの動き(bmo・mmo)は「弾の演出セット」に入れた。単独の商品はない。

# 引き継ぎメモ(弾幕メーカー)

次に作業する人(Claude Code・Koshin)向けの、コードを読んでもわかりにくい覚え書き。

## アプリ内課金の「参照名」
- 参照名は、App Store Connect(ASC)と RevenueCat の画面で商品を見分ける名前。審査には出ない。ASC の商品ページの「参照名」欄から後で直せる(IDは直せない)。
- 付け方: バラのパターンは `<英語名> Pattern`、全部入りは `Pattern Pack` / `Pattern Pack 2`。商品IDは `com.koshin.danmakumaker.<id>`。
- 元の表は `tools/asc_create_iaps.mjs`(ASC)と `tools/rc_create_products.mjs`(RevenueCat)。**アプリ内の名前を変えたら、この表の表示名も直し、ASC の「ローカライズ」の表示名も手で直す**(参照名も直せるが、審査には出ないので、表示名だけ合わせれば足りる)。
- 注意: 参照名は旧名のまま残るものがある。
  - `pattern.beam` … 参照名は `Beam Pattern`(旧「光線」)のまま。アプリ内の名前は「一列弾」/ Bullet Line に変え、ASC の表示名は「一列弾の弾幕」/「Bullet Line Pattern」に直した(承認済みの表示名を直すと、新しい表示名が「提出準備中」の別の行として並び、審査に通ると切り替わる。そのため `pattern.beam` も審査の下書きに入れる)。

### 弾幕パック2(2026-10-31 追加。12商品)
| 商品ID(`com.koshin.danmakumaker.` の後) | 参照名 | 価格 |
|---|---|---|
| pattern.mine | Mine Pattern | ¥300 |
| pattern.meteor | Meteor Pattern | ¥300 |
| pattern.gridLaser | Grid Laser Pattern | ¥300 |
| pattern.sweepLaser | Sweeping Laser Pattern | ¥100 |
| pattern.giantOrb | Giant Orb Pattern | ¥100 |
| pattern.bubble | Swelling Bubble Pattern | ¥100 |
| pattern.gravity | Gravity Shot Pattern | ¥100 |
| pattern.orbit | Satellites Pattern | ¥100 |
| pattern.snake | Snake Pattern | ¥100 |
| pattern.shatterRing | Shatter Ring Pattern | ¥100 |
| pattern.homingRing | Homing Ring Pattern | ¥100 |
| patternpack2 | Pattern Pack 2 | ¥600 |

- 弾幕パック1(11個)と同じ数に保つ。パック1は `patternpack`(参照名 `Pattern Pack`)。
- 既存の別系統: `patternmaker`(参照名 `Pattern Maker`、¥1,000)、`lifetime`(参照名 `Lifetime Pack`、¥3,000)。

## 1.0.5 の審査提出まで(2026-11-01 時点)
- 1.0.4(ビルド28)は「審査待ち」だったので、審査から削除し、同じバージョンページの番号を 1.0.5 に書き換えて、ビルド35を選んだ。
- Firebase(functions と firestore.rules)は反映済み。課金12商品は ASC・RevenueCat に登録済み。説明文・新機能(日英)、App プライバシー(デバイスID に「アプリの機能」を追加)も更新済み。
- 審査の下書き(アプリ1+課金15=16件)に入れてある。課金15は、弾幕パック2の12商品と、1.0.4 の取り下げで外れた `lifetime` と `patternmaker`、表示名を直した `pattern.beam`。
- 2026-11-02: 「審査へ提出」済み(16項目、ビルド35)。実機確認と UMP の巻き戻しはしないと Koshin が判断。
- 2026-11-02: APNs 認証キー(名前 `Danmaku APNs`、Key ID `A6GRJRY39Z`、Team ID `49Q2CLPBWK`、Sandbox & Production)を作り、Firebase の開発用・本番用の両方に登録済み。`.p8` は `~/.local/apns-key/` にあるだけで、リポジトリには入れない(Apple から再ダウンロードはできない)。

## 課金の登録スクリプトの注意
- `tools/asc_create_iaps.mjs` は、`/private/tmp/claude-501/iap_ids.json`(商品ID→ASC のページ番号)があると、その商品を開いて足りない設定(配信地域・価格・表示名・画像)を補う。**ファイルがないと、同じ商品IDをもう一度作ろうとして失敗する**(今回、gridLaser などが途中で止まった原因)。止まったら、一覧からIDを集めてこのファイルを作り、1商品ずつ流し直す。
- 審査用スクリーンショットは、アップロードが終わる前にページを移ると途切れる。アップロード後は30秒以上待つ。
- RevenueCat のスクリプト(`rc_create_products.mjs`)は、商品ごとにタブを開いたままにする。流し終わったらタブを閉じる(20枚を超えると Chrome が固まる)。

## ASC を Playwright で操作するときの癖(今回わかったこと)
- ビルドを外したら **「保存」を押す**。押さないと、再読み込みで元に戻る。
- ビルド欄の削除ボタンは、行にホバーすると出る(`td:last-child button`、`force: true`)。
- Mac が重いと `connectOverCDP` がタイムアウトする。専用 Chrome を閉じて開き直し、少し待つと直った。

## スワイプ弾幕(新モード、2026-11-02 時点で仕様のみ)
- ブランチ `swipe-mode-spec`。仕様書 `docs/SWIPE_MODE.md`、ブラウザ試作 `docs/swipe_prototype.html`(手ざわりと演出の正解。仕様の数値はここから写した)。
- 1.0.5 の審査は通った(2026-11-03 に Koshin が確認)ので、main に入れてよい。ASC では 1.0.6 が「配信準備完了」(公開中、2026-11-03 に画面で確認)。スワイプ弾幕は新しいバージョン(1.1.0 を提案)で出す。実装は仕様書の 13 章の分担どおり。進み具合は下の「実装の進み具合」。
- 決まったこと: 1プレイ=スタミナ1・被弾で終了、点数は上限なし(兆・億・万、英語はカンマと K〜Dc の後は指数)、ランダムの並びで序盤は易しく、サーバーが配る乱数の種でランキングを検証、ボットでクリアできると確かめたクリップだけ流す、回復ドリンク ¥120、無限スタミナパス 月額 ¥980(ランキングは割り切って対象にする、無料体験なし)。
- 出す前に必ず: 永久買い切りの説明に「消耗品と定期購読は含みません」を足す。RevenueCat を Firebase の uid で `logIn` する変更は、既存の購入の復元が壊れないか実機で確かめる。

### 実装の進み具合(スワイプ弾幕)
- 済み(`DanmakuCore`、テスト 266 件が通る): `BigScore`(上限なしの点数)、`ScoreFormat`(日本語・英語の表示)、`SwipeScoring`(点数・連続・コンボ・ボム)、かすりの判定(`Simulation`)、`SwipeClip`(早送り・安全な位置・バリア)、`SwipeClipPicker`(10 秒の区間の選び方)、`SwipeFeed`(連続に合わせた並び)、`SwipeRun`(1 プレイ分の記録から点数を計算し直す。アプリとサーバーの基準)。点数の正解は Python の整数で別に計算した値。
- 試作の不具合を直した: ボムが弾の配列を回している最中に弾を消していて、最初のボムで落ちていた。仕様 5 章に「ボムはそのステップの弾の処理が終わった後に出す。被弾したステップでは出さない」と書いた。**Claude.ai に公開してある試作のリンクは古いまま**(修正は `docs/swipe_prototype.html` にだけ入っている)。
- 次: サーバー(TypeScript): `fullsim.ts` に同じ手順(スワイプ用の作り方・かすり・`SwipeScoring`・`SwipeClip`・`SwipeFeed`・`SwipeRun`)を移し、Swift と一致するテスト(フィクスチャ)を作る → クリップの保存・候補の一覧・スタミナ・記録の検証 → アプリ(SwiftUI・SpriteKit)→ 課金の登録 → TestFlight。
- ブラウザのログイン(2026-11-03 確認): ASC・RevenueCat・Apple Developer は専用 Chrome(`open -na "Google Chrome" --args --remote-debugging-port=9222 --user-data-dir=$HOME/.local/chrome-debug`)でログイン済み。Chrome が 1 つだけのときのポートは `127.0.0.1:9222`(`[::1]` ではない)。

## スワイプ弾幕 1.1.0 の進み具合（2026-11-03 夜）

完了:
- DanmakuCore（SwipeClipPlayer まで）、サーバー TS の移植（fullsim.ts の createSim / swipe.ts / swipebot.ts / stamina.ts / swipefns.ts）、Swift↔TS の一致テスト（CI の Xcode 26 でも一致）、エミュレーター通しテスト、ルールのテスト
- アプリ: Swipe/ 一式（SwipeHomeView / SwipeModel / SwipeScene / SwipeAudio / SwipeService / SwipeConfig）、10 言語の文言、本編の「もう一度」は広告なし・全画面広告は 2 プレイごと（やめるとき）・クリア後に広告でごほうび・スワイプは 15 本ごとに全画面広告
- TestFlight: 1.1.0 (37) が ASC に届いた。TestFlight・審査ビルドは swipe_enabled に関わらずスワイプ弾幕が出る（SwipeConfig.isSandbox）
- ASC: 回復ドリンク（消耗型 com.koshin.danmakumaker.stamina.drink、ID 6830164751、価格は ¥100 にした。¥120 は「他の価格を確認」から選べる）、Stamina Pass グループ（22541161）と月額 無限スタミナパス（com.koshin.danmakumaker.pass.stamina.monthly、ID 6830171590、¥980）。日本語・英語の表示名入力済み。永久買い切りの説明文を更新（消耗品と定期購読は除く）
- RevenueCat: 商品 2 つを追加、Webhook（購入通知）を追加（合言葉は /tmp/rc_secret と Firebase の REVENUECAT_WEBHOOK_SECRET に同じ値）

残り:
1. 本番デプロイ（Koshin が `firebase deploy --only firestore:rules,functions,remoteconfig --project danmaku-maker`）。済んだら Cloud Scheduler で swipeCheckMissingClips → swipeBuildPool を「強制実行」して候補を作る
2. ASC: 2 つの課金の審査用スクリーンショット（CI の UI Screenshots の成果物 swipe_stamina を使う）、1.1.0 のバージョン作成・説明文（スワイプ弾幕と課金の記載、EULA リンク）・ビルド 37 以降を選択・課金 2 つとドリンクを提出物に追加
3. 実機確認（TestFlight、Koshin）: 遊べる・音・触感・購入（サンドボックス）・RevenueCat の logIn 後の購入復元
4. 「審査へ提出」は Koshin

---

## 2026-11-09 の作業メモ(swipe-mode-spec)

アプリ 1.2.0(旧 1.1.3)の内容と、**サーバーのデプロイ待ちの項目**。

### 入れたもの
- 世界のステージ: 動くミニプレビュー・流れるタイトル・見せ場の開始秒・プレビューなし(ネタバレ防止)・長押しで大きく再生
- 称号: スコア達成4段階、月間ランキング(毎月1日 0:00 JST で区切り)の順位報酬(王冠・メダル・上位%)。称号は永久。王冠・名前の色は次の月まで
- エディタ: 弾の形(標準/くの字/丸)、発射間隔 15 秒まで、ボスの動き 7 種類(上下・円・8の字・ワープを追加)
- 世界のステージ: 作者で絞り込み
- 設計書: `docs/ADS_PROPOSAL.md`(フェーズ4)、`docs/FRIEND_INVITE_DESIGN.md`(フェーズ3)、`docs/BOSS_ROSTER_PLAN.md`(ボス6体の移植計画)

### デプロイ(本番)が必要なもの — 1.2.0 の TestFlight で確認する前に
フェーズ1の関数(開始秒・プレビューなし)は、デプロイ済み。それ以降の、次の3つが未デプロイです。
1. `firebase deploy --only functions`(`FUNCTIONS_DISCOVERY_TIMEOUT=120` を付ける): 称号・月間ランキング(`swipeMonthlyAward`、毎月1日 0:05 JST)・`setTitle`・発射間隔/弾の形/ボスの動きの検証
2. `firebase deploy --only firestore:rules`: `titleState` / `publicProfiles`
3. `firebase deploy --only firestore:indexes`: 作者での絞り込み用の索引(作成に数分かかる)
- 先にサーバーを出さないと、新しいアプリの「今月」ランキング・称号・作者での絞り込みは動きません(古いサーバーの応答は、アプリ側で月間として見せないようにしてあります)。
- 発射間隔が 2 秒を超えるステージ・新しいボスの動きは、**古いアプリ(1.1.2 以前)では、間隔 2 秒・横の動きに丸められて遊ばれる**ため、クリア記録の検証がずれることがあります。

### テスト(すべて通過)
`cd DanmakuCore && swift test` / `cd firebase/functions && npm run lint && npm test && npm run test:rules && npm run test:emu`(JDK の環境変数と、先に `npm run build` が要る)

---

## 2026-11-10 の追加分(swipe-mode-spec)

### 入れたもの
- ボスの動き: 「逆向き」スイッチ(横ゆっくり・横はやい・円・8の字)。保存の形は動き番号 7〜10(サーバーは 0〜10 を受け付ける)
- ボスの位置: エディタの小さな操作盤でドラッグして決める(`bossX` 0.2〜0.8 / `bossY` 0.1〜0.3、0.05 刻み。標準は x=0.5, y=0.2 で保存しない)。ボス戦・ダメージ勝負・連戦のボス場面。専用の絵を持つボス(堕天使)は対象外
- 発射台の「左右反転(線対称)」(`mir: 1`): 反転した世界で撃って、出た弾を反転して戻す。自機を狙う弾は本物の自機に向かう。カーブ・蛇行・光線のなぎ払い・回る破片/輪は、回る向きも反対になる。描いた軌道(custom)は位置だけ反転
- 弾の形: 標準はどのパターンも丸(以前は渦巻き・ブーメランが自動でくの字だった)。くの字は発射台で選んだときだけ
- スワイプのランキング: 「累計」→「歴代」(10言語)。ランキング・称号の画面を、標準の一覧ではなくゲームの部品で作り直し
- 世界のステージの一覧: 長いタイトルの横はみ出し、スクロール、行のタップを修正。ミニプレビューの弾を、ゲーム本体と同じ絵(白い芯つき)に
- 設定 > 「要望・ご意見を送る」(`sendFeedback`): 内容は Firestore の `feedback` に必ず残り、メール設定があれば koushin0224@icloud.com と koshinstudio88@gmail.com に転送される。1分に1回・1日5回まで

### 要望メールの送信設定(Koshin が必要)
メールの送信元(SMTP)は、このプロジェクトにまだ設定がありません(他のアプリの設定は、別プロジェクトなので触っていません)。次の2つを関数の環境変数に入れると、転送が始まります。入れるまでは、要望は `feedback` コレクションに溜まるだけです。
- `FEEDBACK_SMTP_URL` 例: `smtps://送信用アドレス:アプリパスワード@smtp.gmail.com:465`(Gmail の「アプリ パスワード」を使う)
- `FEEDBACK_FROM` 例: `弾幕メーカー <送信用アドレス>`
置き場所: `firebase/functions/.env.danmaku-maker`(`.gitignore` 済み)に書いて、`firebase deploy --only functions` で反映。

### デプロイ(本番)が必要なもの
関数(`sendFeedback` の追加・反転/ボス位置/動き番号の検証)と、Firestore ルール(`feedback` / `feedbackLimits`)。
- 古いアプリ(1.1.2 以前)は、`mir` / `bossX` / `bossY` を無視して遊ぶ。クリア記録の検証がずれることがある

## 2026-11-10 友達招待の準備(進捗)
- AppsFlyer アカウント作成済み(ログイン: koshin@koshinstudio.com。koshinstudio.com は Cloudflare Email Routing で koushinsumomo@gmail.com に転送)。
- アプリ登録済み(iOS: id6824245206、通貨 JPY、タイムゾーン Tokyo)。開発者キーは AppsFlyer の My Apps / SDK で確認(コードやチャットに書かない)。
- OneLink テンプレート作成済み: サブドメイン `danmaku-maker.onelink.me`、テンプレート ID `F1m3`(テスト用リンク https://danmaku-maker.onelink.me/F1m3/m1bfz05r)。
- Apple: DeviceCheck 鍵 作成済み(鍵ID 8VG2XQRPN3、ファイル ~/.local/keys/AuthKey_8VG2XQRPN3.p8 ※再ダウンロード不可)。App ID の Associated Domains は既にオン。
- 残り: appsflyer ブランチの合流、project.yml の Associated Domains に `applinks:danmaku-maker.onelink.me` を追加、開発者キーの設定、DeviceCheck 鍵を Firebase シークレットに登録(鍵IDとチームID 49Q2CLPBWK)、サーバー・アプリの実装(docs/FRIEND_INVITE_DESIGN.md)。

## 2026-11-10 友達招待の実装(コミット済み・本番デプロイ前)
- サーバー: `firebase/functions/src/invite.ts`(getInviteInfo / registerInvite / claimFounder、遊んだ回数の数え上げは submitResults と swipeSubmitRun から)。Firestore: inviteState(本人だけ読める)・invites・inviteCodes(サーバーだけ)。テスト: test/emu/invite.test.ts、unit.test.ts
- ごほうび(今は称号+回復ドリンク): 招待された人 = 称号「おそろいの仲間」+ドリンク2本、招待した人 = 1人目「おそろいの仲間」、3/5/10人目で inv3/inv5/inv10(10人まで)。パーツのデザインが決まったら差し替える。「初期プレイヤー」は環境変数 FOUNDER_CUTOFF_MS(この時刻より前に作ったアカウントだけ)を入れるまで配らない。
- 端末の判定(DeviceCheck)は、環境変数 DEVICECHECK_P8(鍵の base64)・DEVICECHECK_KEY_ID(8VG2XQRPN3)・DEVICECHECK_TEAM_ID(49Q2CLPBWK)が揃うと有効。無ければ判定なし。
- アプリ: `Services/InviteService.swift`、`InviteView.swift`(設定 > 友達を招待)、OneLink 受け取りは AttributionService(UDL)。リンク: https://danmaku-maker.onelink.me/F1m3?deep_link_value=invite&deep_link_sub1=<コード>。project.yml の APPSFLYER_DEV_KEY が空のあいだは計測・OneLink の自動受け取りは止まる(手入力のコードは動く)。
- 手元の Xcode 15.2 では AppsFlyer 7.0.4 のリンクが通らない(swift_FORCE_LOAD。コンパイルまでは通る)。CI の Xcode 26 で確認する。
- 世界のステージ一覧の「長押しで大きなプレビュー」は、不具合のもとなので削除した。

---

## 2026-11-11 デザインの一新(ブランチ `design-refresh`。`swipe-mode-spec` から分岐、未合流)

- 見た目の決まりは `DanmakuApp/DesignSystem.swift` にまとめた(色 `GameStyle`、字体 `Font.display`、角の形 `PixelRect`、厚みのあるボタン `KeyCap`、文字の厚み `.thick`)。新しい画面も、ここの部品と色を使う。`RoundedRectangle` / `Capsule` / ぼかした `.shadow` / グラデーションは使わない
- メニューのテーマは 3 つ: 従来(既定。一新する前の見た目。丸い角・ピンクのグラデーション・丸ゴシック。ぼかした影もここだけ)、アーケード(黄色+黒文字、ドット絵の角、Dela Gothic One)と、幻想(金と朱、斜めの角、明朝)。設定 > 表示 > メニューのテーマ。保存先は UserDefaults の `ui.theme`。変えると、いちばん外側の画面を `.id` で作り直す。画面確認用の起動引数は `-ui-theme gensou`
- 色は `GameStyle.yellow` などを通す(メニューで `Color(Palette.gold)` や `Color(Palette.bullets[n])` を直接使うと、テーマが効かない。緑は `GameStyle.green`、紫は `violet`、水色は `cyanColor`)。例外は、実際の弾の色を見せる場所(紙吹雪・ホームの弾・色の選択肢)だけ。ゲーム中(SpriteKit)は、これまで通り `Palette` と `Skin`
- プレイヤーが付けた名前(ステージ名・作者名・ランキングの名前)には `Font.display` を使わない(どの言語でも読めるように、標準の字体)
- 確認の状況: 1 つ目のコミット(アーケードの見た目)は、CI(UI Screenshots)でビルドが通り、主な画面のスクリーンショットを確認済み。**2 つ目のコミット(テーマの切り替え・崩れの修正)は、GitHub Actions が支払い・利用上限の理由で動かず、未ビルド**。Actions が動くようになったら、`design-refresh` で UI Screenshots を流して確かめる(幻想テーマの画面も撮るようにしてある)
- 画面確認(UI Screenshots)の起動引数: `-ui-theme arcade|gensou|classic`、`-swipe-on`(スワイプのタブを出すだけ。CI は Remote Config を持たないので、これがないとタブが 3 つで撮れる)、`-open-swipe`(スワイプの画面を開く)
- 3 テーマの見比べ画像は `docs/design_compare/`(ホーム・エディタ・ショップ・設定・クリア)。初期設定は「従来」に決めた(2026-11-11、Koshin)

## 2026-11-26 12月の月間ランキングの自機「聖夜」(xmas-150、1.5.0 に入れる)
- 12月(2026-12)の月間ランキングで配る自機を、金ではなく「聖夜」(`<機種>_holly`)にした。配り方(順位ごとの機数・並び)は金と同じ。ない月は金のまま。
- 月と色の対応は2か所で同じにする: サーバー `firebase/functions/src/titles.ts` の `MONTHLY_SHIP_COLOR`、アプリ `ShipSkin.monthlyRewardColor`。
- 絵は `art/rewards/<機種>_holly/`。作り直し・来月以降の色は `art/rewards/_tools/make_monthly_ship.py`(steel の絵を部位ごとに色替え)。
- 賞品の画面(SeasonPrizesView)は、限定の色の月だけ「12月だけの限定！」の帯と、聖夜の自機・専用の注意書きを出す。
- **配るのは 2027/1/1 0:05 の `swipeMonthlyAward`。それまでに functions のデプロイが必要**(アプリの 1.5.0 も、それまでに出しておく。1.4.x の人は、もらっても 1.5.0 に上げるまで見えない)。
- ついでに直したもの: 招待の画面の「招待でもらった自機 ○/31」に、ランキングでもらった金・聖夜の自機が数えられていたのを外した。

## 2026-12-27 月間ランキングの特別な賞品が決まっていない月は「準備中」(ブランチ season-prize-tbd)
- 賞品の画面(SeasonPrizesView)は、特別な賞品が決まっていない月(2027-01 から)は「今月の特別な賞品は準備中です」と出し、自機は出さない。**賞品は自機とは限らない**ので、文言に自機と書かない。称号・王冠・参加賞はそのまま。日本時間の 1 日 0:00 に自動で切り替わる。
- 決まったら: 限定色の自機なら `ShipSkin.monthlyRewardColor`(とサーバーの `MONTHLY_SHIP_COLOR`)、金の自機なら `ShipSkin.goldRewardMonths` に、その月を足す。自機以外なら、賞品の画面とサーバーの配る処理を作り足す。どれもアプリの更新が必要。
- **サーバーは変えていない。このまま 2027/2/1 0:05 になると、金の自機が配られる**。それまでに決めて functions をデプロイする。
