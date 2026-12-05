import XCTest
@testable import DanmakuCore

final class TiedRanksTests: XCTestCase {
    func testEmpty() { XCTAssertEqual(TiedRanks.ranks([Int]()), []) }

    func testNoTies() { XCTAssertEqual(TiedRanks.ranks([100, 120, 130]), [1, 2, 3]) }

    func testTieForFirst() {
        // 同じタイムの1位が2人なら、どちらも1位で、次は3位
        XCTAssertEqual(TiedRanks.ranks([100, 100, 130]), [1, 1, 3])
    }

    func testTiesInTheMiddleAndEnd() {
        XCTAssertEqual(TiedRanks.ranks([90, 100, 100, 100, 130, 130]), [1, 2, 2, 2, 5, 5])
    }

    func testDamageOrderToo() {
        XCTAssertEqual(TiedRanks.ranks([500, 500, 300]), [1, 1, 3])
    }

    func testClearTimeText() {
        let r = ClearTime.readySteps
        XCTAssertEqual(r, 144)
        XCTAssertEqual(ClearTime.text(ticks: 0), "0.00")
        XCTAssertEqual(ClearTime.text(ticks: r), "0.00")
        XCTAssertEqual(ClearTime.text(ticks: r + 1), "0.01")     // 0.0083 → 0.01
        XCTAssertEqual(ClearTime.text(ticks: r + 120), "1.00")
        XCTAssertEqual(ClearTime.text(ticks: r + 1200 + 6), "10.05")
        XCTAssertEqual(ClearTime.text(ticks: r + 12345), "102.88") // 102.875 → 102.88
    }

    func testSameShownTimeIsSameRank() {
        // 1/120 秒は 1/100 秒より細かいので、ステップ数が違っても見た目が同じタイムがある(10.03 と 10.03)
        let r = ClearTime.readySteps
        let a = r + 1203, b = r + 1204
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(ClearTime.text(ticks: a), ClearTime.text(ticks: b))
        XCTAssertEqual(TiedRanks.ranks([a, b].map { ClearTime.centis(ticks: $0) }), [1, 1])
    }

    func testMatchesOldFormatAwayFromHalfway() {
        // 前の表示(小数の %.2f)と、ちょうど 0.005 のところ以外は同じ
        let r = ClearTime.readySteps
        for k in 0..<20000 where (k * 100) % 120 != 60 {
            let old = String(format: "%.2f", Double(k) * DanmakuConfig.step)
            XCTAssertEqual(ClearTime.text(ticks: r + k), old, "k=\(k)")
        }
    }

    func testFirstTickOfSameTime() {
        for t in 0..<30000 {
            let f = ClearTime.firstTickOfSameTime(ticks: t)
            XCTAssertLessThanOrEqual(f, t)
            if f > 0 {
                XCTAssertEqual(ClearTime.centis(ticks: f), ClearTime.centis(ticks: t))
                XCTAssertLessThan(ClearTime.centis(ticks: f - 1), ClearTime.centis(ticks: t))
            }
        }
    }
}
