import XCTest

/// 1.7.0 で足したものを、ロボットが実際に画面を押して確かめる。課金は `-unlock-all` で全部使える状態にする(購入ボタンは押さない)
final class Release170UITests: XCTestCase {
    private var app: XCUIApplication!
    private var lang: String { ProcessInfo.processInfo.environment["UI_LANG"] ?? "ja" }
    private var step = 0

    override func setUpWithError() throws { continueAfterFailure = false }

    /// extra は、そのテストだけの起動引数
    private func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        var args = ["-uitest-invincible", "-no-ads", "-no-audio", "-no-debug-overlay", "-no-update-check", "-unlock-all",
                    "-AppleLanguages", "(\(lang))", "-AppleLocale", lang == "ja" ? "ja_JP" : lang]
        if ProcessInfo.processInfo.environment["UI_BACKEND"] == "emulator" { args.append("-use-emulator") }
        if let size = ProcessInfo.processInfo.environment["UI_TEXT_SIZE"] { args += ["-UIPreferredContentSizeCategoryName", size] }
        app.launchArguments += args + extra
        addUIInterruptionMonitor(withDescription: "system alert") { alert in
            for label in ["許可しない", "Don’t Allow", "Don't Allow", "Appに追跡しないように要求", "Ask App Not to Track", "OK"] where alert.buttons[label].exists {
                alert.buttons[label].tap(); return true
            }
            return false
        }
        app.launch()
        let ok = app.buttons["reward.notice.ok"]
        if ok.waitForExistence(timeout: 3) { ok.tap() }
    }

    // MARK: - 部品(FlowUITests と同じ)

    private func snap(_ name: String) {
        step += 1
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = String(format: "%@_%02d_%@", lang, step, name)
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    @discardableResult
    private func tap(_ id: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let e = el(id)
        if !e.waitForExistence(timeout: min(timeout, 4)) { _ = find(id) }
        if !e.waitForExistence(timeout: timeout) {
            snap("missing-\(id)")
            XCTFail("「\(id)」が見つからない", file: file, line: line)
            return e
        }
        if !hittable(e) { scrollTo(e) }
        e.tap()
        return e
    }

    private func exists(_ id: String, timeout: TimeInterval = 8) -> Bool { el(id).waitForExistence(timeout: timeout) }

    /// 画面を送る。真ん中をなぞると、スライダーの値が動いて送れない(スライダーは縦の指の動きも拾う)ので、何もない左の端をなぞる
    private func swipe(up: Bool, fast: Bool = false) {
        let x = 0.025
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: up ? 0.78 : 0.3))
        let b = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: up ? 0.3 : 0.78))
        a.press(forDuration: 0.05, thenDragTo: b, withVelocity: fast ? .fast : .slow, thenHoldForDuration: fast ? 0.05 : 0.25)
    }

    /// 画面を送っている間に消える部品があるので、あることを確かめてから聞く
    private func hittable(_ e: XCUIElement) -> Bool { usleep(400_000); return e.exists && e.isHittable }

    /// 押せる位置まで送る(上か下か、近いほうへ。画面の外なら、まず下へ、だめなら上へ)
    private func scrollTo(_ e: XCUIElement) {
        if hittable(e) { return }
        let frame = app.windows.firstMatch.frame
        for _ in 0..<12 where !hittable(e) {
            if e.exists && e.frame.minY < frame.minY + 80 { swipe(up: false) } else { swipe(up: true) }
        }
    }

    /// 探す(エディタは、画面の近くのカードだけを作る)。今の位置 → 下へ送りながら → いちばん上から下へ
    private func find(_ id: String) -> XCUIElement {
        let e = el(id)
        if e.waitForExistence(timeout: 2) { scrollTo(e); return e }
        for _ in 0..<12 where !e.exists { swipe(up: true) }
        if !e.exists {
            scrollToTop()
            for _ in 0..<24 where !e.exists { swipe(up: true) }
        }
        if e.exists { scrollTo(e) }
        return e
    }

    private func openEditor() {
        tap("home.create", timeout: 20)
        if exists("editor.namePrompt.go", timeout: 3) { tap("editor.namePrompt.go") }
        XCTAssertTrue(exists("editor.close"), "エディタが開かない")
    }

    /// 発射台 index のパターンを選ぶ(一覧を開いて、そのパターンのタイルを押す)
    private func choosePattern(_ raw: String, index: Int = 0) {
        let toggle = find("emitter.pattern.toggle.\(index)")
        XCTAssertTrue(toggle.exists, "パターンの一覧を開くボタンがない")
        toggle.tap()
        let tile = find("emitter.pattern.\(index).\(raw)")
        XCTAssertTrue(tile.exists, "パターン \(raw) のタイルがない")
        tile.tap()
    }

    /// テストプレイを数秒流して、撮ってから戻る(落ちない・止まらないことを確かめる)
    private func testPlay(_ name: String, seconds: UInt32 = 4) {
        var test = find("editor.test")
        for _ in 0..<5 where !hittable(test) { sleep(1); test = find("editor.test") }
        XCTAssertTrue(test.exists, "テストプレイのボタンがない")
        test.tap()
        XCTAssertTrue(exists("play.quit", timeout: 20), "\(name): テストプレイが始まらない")
        sleep(seconds)
        snap("play-\(name)")
        sleep(2)
        snap("play-\(name)-later")
        if el("play.quit").exists { el("play.quit").tap() } else if el("result.back").exists { el("result.back").tap() }
        XCTAssertTrue(exists("editor.close", timeout: 15), "\(name): テストプレイからエディタへ戻れない(落ちた?)")
    }

    private func scrollToTop() { for _ in 0..<10 { swipe(up: false, fast: true) } }

    private func menu(_ index: Int, _ label: String) {
        scrollToTop()
        find("emitter.menu.\(index)").tap()
        let b = app.buttons[label].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 5), "メニューに「\(label)」がない")
        b.tap()
    }
    private func drag(_ e: XCUIElement, from a: (Double, Double), to b: (Double, Double)) {
        e.coordinate(withNormalizedOffset: CGVector(dx: a.0, dy: a.1))
            .press(forDuration: 0.1, thenDragTo: e.coordinate(withNormalizedOffset: CGVector(dx: b.0, dy: b.1)), withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    // MARK: - テスト

    func testPack5InBoss() {
        for n in 10..<18 {
            launch(["-demo170", "\(n)"])
            XCTAssertTrue(exists("play.quit", timeout: 25), "パック5の \(n) が始まらない")
            sleep(4); snap("pack5-\(n)")
            sleep(2); snap("pack5-\(n)-later")
            XCTAssertTrue(el("play.quit").exists || el("result.back").exists)
            app.terminate()
        }
    }

    func testBeamControls() {
        launch(["-editor.advanced.v1", "YES", "-demo170-edit", "2", "-editor-scroll", "emitter.card.0", "0.6"])
        XCTAssertTrue(exists("editor.close", timeout: 20)); sleep(5)
        XCTAssertTrue(find("emitter.beam.width.0").exists, "光線の太さがない"); snap("beam-width")
        XCTAssertTrue(find("emitter.bossstart.0").exists, "撃ち始めがない"); snap("boss-start")
    }

    func testLocks() {
        launch(); openEditor()
        tap("editor.level.true")
        menu(0, "項目ごとにロック")
        snap("lock-mode")
        find("emitter.lock.0.c").tap()
        find("emitter.lock.0.k").tap()
        snap("lock-picked")
        scrollToTop()
        find("emitter.lock.close.0").tap()
        XCTAssertFalse(el("emitter.lock.0.c").exists, "選び終わっても、ロックのボタンが残っている")
        let c = find("slider.value")
        XCTAssertTrue(c.exists)
        scrollToTop(); choosePattern("swirl")
        scrollToTop(); snap("lock-after-pattern")
        for _ in 0..<3 { swipe(up: true); snap("lock-rows") }
        // 発射台ごとロック → 触れない → 解除
        menu(0, "この発射台をロック")
        scrollToTop()
        XCTAssertTrue(find("emitter.lock.close.0").exists, "ロック中の知らせが出ない")
        snap("locked-all")
        testPlay("locked")
        scrollToTop()
        find("emitter.lock.close.0").tap()
        XCTAssertTrue(el("emitter.lock.close.0").waitForNonExistence(timeout: 5), "解除しても、ロック中のまま")
    }

    func testRideAndEffects() {
        launch(["-editor.advanced.v1", "YES", "-demo170-edit", "3", "-editor-scroll", "emitter.card.1", "0.15"])
        XCTAssertTrue(exists("editor.close", timeout: 20)); sleep(5)
        let ride = find("emitter.ride.1.1")
        XCTAssertTrue(ride.exists, "弾に乗せるの選択がない")
        XCTAssertTrue(ride.isSelected)
        find("emitter.ride.1.0").tap()
        XCTAssertFalse(el("emitter.ride.1.1").isSelected); snap("ride-off")
        find("emitter.ride.1.1").tap()
        XCTAssertTrue(el("emitter.ride.1.1").isSelected); snap("ride-on")
        for f in ["tail.long", "tail.short", "hue", "birth", "spin", "pulse"] { find("emitter.fx.1.\(f)").tap() }
        XCTAssertTrue(el("emitter.fx.1.tail.short").isSelected, "尾の短めが選ばれていない")
        XCTAssertFalse(el("emitter.fx.1.tail.long").isSelected, "尾の長めと短めが、両方選ばれている")
        snap("fx")
        testPlay("ride-fx", seconds: 6)
        // 乗せているほうを消すと、乗る設定も外れる
        scrollToTop()
        find("emitter.delete.0").tap()
        if exists("dialog.action", timeout: 2) { tap("dialog.action") }
        XCTAssertTrue(el("emitter.card.1").waitForNonExistence(timeout: 5))
        snap("carrier-removed")
        testPlay("after-remove")
    }

    func testPhaseHomes() {
        launch(); openEditor()
        tap("editor.mode.boss"); tap("editor.level.true")
        let row = find("editor.phases.home.1")
        XCTAssertTrue(row.exists, "段階ごとの位置がない")
        let before = row.label
        row.tap()
        let pads = app.descendants(matching: .any).matching(identifier: "editor.boss.position")
        XCTAssertTrue(pads.firstMatch.waitForExistence(timeout: 5))
        let pad = pads.element(boundBy: pads.count - 1)
        scrollTo(pad)
        snap("home-open")
        drag(pad, from: (0.5, 0.4), to: (0.25, 0.3))
        XCTAssertNotEqual(find("editor.phases.home.1").label, before, "位置を動かしても、表示が変わらない")
        XCTAssertEqual(el("editor.phases.home.2").label.contains("X"), false, "動かしていない段階まで変わった")
        snap("home-moved")
        testPlay("phase-home", seconds: 8)
        XCTAssertNotEqual(find("editor.phases.home.1").label, before, "戻ると、位置が消えている")
    }

    func testMotionAndDuplicate() {
        launch(); openEditor()
        tap("editor.mode.boss"); tap("editor.level.true")
        let m = find("editor.motion.boss.6")
        XCTAssertTrue(m.exists, "ボスの絵の動きがない")
        m.tap(); snap("motion")
        testPlay("motion-pulse")
        tap("editor.close")
        tap("home.tab.mine")
        let copies = app.descendants(matching: .any).matching(identifier: "mystage.duplicate")
        XCTAssertTrue(find("mystage.duplicate").exists)
        let n = copies.count
        find("mystage.duplicate").tap()
        sleep(1)
        XCTAssertEqual(copies.count, n + 1, "複製しても、増えない")
        snap("duplicated")
    }

    func testPatternMaker() {
        launch(["-maker-demo"])
        tap("tab.shop", timeout: 20); tap("shop.tab.patterns")
        if !el("maker.canvas").waitForExistence(timeout: 3) { _ = find("maker.open") }
        let canvas = el("maker.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "弾幕作成モードが開かない")
        snap("maker")
        XCTAssertFalse(el("maker.undo").isEnabled)
        // いちばん近い点をつかんで曲げる
        drag(canvas, from: (0.5, 0.4), to: (0.65, 0.6)); snap("maker-bent")
        XCTAssertTrue(el("maker.undo").isEnabled, "曲げても、戻すが押せない")
        tap("maker.smooth"); snap("maker-smooth")
        tap("maker.even"); snap("maker-even")
        tap("maker.tool.source")
        drag(canvas, from: (0.5, 0.2), to: (0.8, 0.5)); snap("maker-source")
        // 描くモードで押しただけでは、線が消えない
        tap("maker.tool.draw")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
        XCTAssertTrue(el("maker.save").isEnabled, "押しただけで、線が消えた")
        snap("maker-tap")
        for _ in 0..<4 { tap("maker.undo") }
        XCTAssertFalse(el("maker.undo").isEnabled, "全部戻しても、戻すが押せるまま")
        tap("maker.save"); snap("maker-saved")
        let edit = find("maker.saved.edit")
        XCTAssertTrue(edit.exists); edit.tap()
        snap("maker-loaded")
    }

    func testAnimatedImages() {
        launch(["-demo-gif", "-demo170", "4"])
        XCTAssertTrue(exists("play.quit", timeout: 20)); sleep(3)
        for i in 0..<4 { snap("gif-mook-ship-\(i)"); usleep(300_000) }
        app.terminate()
        launch(["-demo-gif", "-demo170", "5"])
        XCTAssertTrue(exists("play.quit", timeout: 20)); sleep(3)
        for i in 0..<4 { snap("gif-boss-\(i)"); usleep(300_000) }
    }

    /// 写真の画面から GIF を選ぶ(CI が、写真に GIF を1枚入れておく)
    func testPickGif() throws {
        launch(["-open-shop", "-shop-focus", "customimages"])
        find("shop.custom.anim.boss.idle").tap()
        let photo = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info'")).firstMatch
        guard photo.waitForExistence(timeout: 90) else { snap("picker-unknown"); throw XCTSkip("写真の画面の作りが分からない") }
        snap("picker")
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()   // 別のアプリの画面なので、場所で押す
        XCTAssertTrue(el("shop.custom.anim.delete.boss.idle").waitForExistence(timeout: 15), "GIF を選んでも、登録されない")
        snap("picked")
    }

    /// 前からある機能が壊れていないか: 連戦・竜王・既存の弾幕
    func testOldFeatures() {
        for n in 20..<26 {
            launch(["-demo170", "\(n)"])
            XCTAssertTrue(exists("play.quit", timeout: 25), "\(n) が始まらない")
            sleep(5); snap("old-\(n)")
            XCTAssertTrue(el("play.quit").exists || el("result.back").exists)
            app.terminate()
        }
        launch(["-demo170-edit", "3"])
        XCTAssertTrue(exists("editor.close", timeout: 20))
        tap("editor.mode.sequence")
        XCTAssertTrue(find("editor.wave.add.boss").exists)
        snap("sequence")
    }

    /// 連戦: いちばん下の「場面を足す」まで送れて、足せる(送るたびの画面も残す)
    func testSequenceReachesBottom() {
        launch(["-demo170-edit", "3"])
        XCTAssertTrue(exists("editor.close", timeout: 20))
        tap("editor.mode.sequence")
        sleep(1)
        let add = el("editor.wave.add.boss")
        // 下へ送っているのに上へ戻されないこと: 場面2の見出し(消すボタン)の位置が、送るたびに上がり続ける
        let second = el("editor.wave.delete.1")
        var last = CGFloat.infinity
        for n in 1...40 {
            if hittable(add) { break }
            swipe(up: true)
            let y = second.exists ? second.frame.minY : -.infinity
            if y != -.infinity {
                XCTAssertLessThan(y, last + 5, "\(n) 回目で上へ戻された")
                last = y
            }
            print("SEQ \(n) y=\(y)")
            if n % 3 == 0 { snap("seq-\(n)") }
        }
        snap("seq-end")
        XCTAssertTrue(hittable(add), "場面を足すボタンまで送れない")
        add.tap()
        sleep(1); snap("seq-added")
        XCTAssertTrue(find("editor.wave.delete.2").exists, "場面が増えていない")
        snap("seq-third")
    }

    /// ふつうのステージ: 発射台のカードが並ぶ画面でも、下へ送っているのに上へ戻されない
    func testEditorScrollIsSteady() {
        launch(["-demo170-edit", "3"])
        XCTAssertTrue(exists("editor.close", timeout: 20))
        let add = el("editor.add"), card = el("emitter.card.1")
        var last = CGFloat.infinity
        for n in 1...30 {
            if hittable(add) { break }
            swipe(up: true)
            if card.exists {
                let y = card.frame.minY
                XCTAssertLessThan(y, last + 5, "\(n) 回目で上へ戻された")
                last = y
                print("CARD \(n) y=\(y)")
            }
            if n % 3 == 0 { snap("scroll-\(n)") }
        }
        snap("scroll-end")
        XCTAssertTrue(hittable(add), "発射台を足すボタンまで送れない")
    }

    /// ショップ: まだ売り出せない商品は「準備中」で押せない。売っている商品は値段が出る
    func testShopSoon() {
        launch(["-shop-soon", "-own", "customimages"])
        tap("tab.shop", timeout: 20)
        var seen = 0
        for t in ["patterns", "shots", "looks", "other"] where exists("shop.tab.\(t)", timeout: 3) {
            tap("shop.tab.\(t)")
            for _ in 0..<14 {
                for id in ["patternpack5", "bulletfx", "carrier", "imagemotion"] {
                    let b = el("shop.buy.com.koshin.danmakumaker.\(id)")
                    if b.exists && !b.isEnabled {
                        snap("soon-\(id)"); seen += 1
                    }
                    XCTAssertFalse(b.exists && b.isEnabled, "\(id) が押せてしまう")
                }
                swipe(up: true)
            }
            scrollToTop()
        }
        XCTAssertGreaterThan(seen, 0, "準備中の商品が見つからない")
    }

    /// 世界のステージ: 映っている行のプレビューが全部動く(時間をあけて3枚撮り、見比べる)。描画の回数も書き出す
    func testWorldPreviewsMove() {
        launch(["-world-demo"])
        XCTAssertTrue(exists("frame.meter", timeout: 30))
        for _ in 0..<4 where !hittable(el("frame.meter")) { swipe(up: true) }
        sleep(6)
        for i in 1...3 { snap("move-\(i)"); print("METER \(el("frame.meter").label)"); usleep(1_300_000) }
        for _ in 0..<3 { swipe(up: true) }
        sleep(2)
        for i in 4...6 { snap("move-\(i)"); usleep(1_300_000) }
    }

    /// 必殺技の名前を付けた段階で覚醒しても、名前が出る(続けて撮って、画像で確かめる)
    func testAwakenThenName() {
        launch(["-demo170", "30"])
        for i in 1...60 { snap(String(format: "aw-%02d", i)) }
    }

    /// 通知を聞く画面: 「受け取る」→ OS で許可 → 設定で全種類がオンになっている
    func testNotifyPrimer() {
        launch(["-notify-primer"])
        XCTAssertTrue(exists("notify.primer.yes", timeout: 40)); sleep(1); snap("primer")
        tap("notify.primer.yes")
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = board.alerts.buttons.element(boundBy: 1)
        if allow.waitForExistence(timeout: 10) { snap("os-alert"); allow.tap() }
        sleep(2); snap("after-allow")
        XCTAssertFalse(el("notify.primer.yes").exists, "聞く画面が閉じない")
        tap("tab.settings", timeout: 20)
        for _ in 0..<4 { swipe(up: true) }
        sleep(1); snap("settings-1")
        swipe(up: true); snap("settings-2")
    }
}
