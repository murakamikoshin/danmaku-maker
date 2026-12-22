import XCTest
@testable import DanmakuCore

final class PathEditTests: XCTestCase {
    private let zig: [Double] = (0..<30).flatMap { [Double($0) * 6, $0 % 2 == 0 ? 0.0 : 8.0] }

    func testHandlesCoverBothEnds() {
        for n in PathData.pointRange {
            let h = PathEdit.handles(count: n)
            XCTAssertEqual(h.first, 0); XCTAssertEqual(h.last, n - 1)
            XCTAssertEqual(Set(h).count, h.count); XCTAssertEqual(h, h.sorted())
        }
    }

    func testBendMovesOnlyNearby() {
        let q = PathEdit.bend(zig, at: 10, dx: 20, dy: -10, reach: 5)
        XCTAssertEqual(q[20], zig[20] + 20, accuracy: 1e-9); XCTAssertEqual(q[21], zig[21] - 10, accuracy: 1e-9)
        XCTAssertEqual(q[2 * 15], zig[2 * 15]); XCTAssertEqual(q[2 * 5], zig[2 * 5])
        XCTAssertGreaterThan(q[2 * 12], zig[2 * 12])
    }

    func testSmoothKeepsEndsAndReducesWobble() {
        let q = PathEdit.smoothed(zig)
        XCTAssertEqual(q.count, zig.count)
        XCTAssertEqual(Array(q.prefix(2)), Array(zig.prefix(2))); XCTAssertEqual(Array(q.suffix(2)), Array(zig.suffix(2)))
        XCTAssertLessThan(abs(q[21] - q[23]), 1)
    }

    func testEvenedHasConstantSpeed() {
        let p: [Double] = (0..<20).flatMap { [Double($0 * $0), 0.0] }
        let q = PathEdit.evened(p)
        XCTAssertEqual(q.count, p.count)
        XCTAssertEqual(q[38], 361, accuracy: 1e-6)
        XCTAssertEqual(PathEdit.speed(q, from: 0, to: 5), PathEdit.speed(q, from: 14, to: 19), accuracy: 0.5)
    }

    func testRetimeChangesOnlyOneSection() throws {
        let r = try XCTUnwrap(PathEdit.retimed(zig, from: 10, to: 20, faster: true))
        XCTAssertEqual(r.to, 18); XCTAssertEqual(r.path.count / 2, 28)
        XCTAssertEqual(Array(r.path[0...21]), Array(zig[0...21])); XCTAssertEqual(Array(r.path.suffix(20)), Array(zig.suffix(20)))
        XCTAssertNil(PathEdit.retimed(zig, from: 3, to: 4, faster: true))
        let long = (0..<60).flatMap { [Double($0), 0.0] }
        XCTAssertNil(PathEdit.retimed(long, from: 0, to: 10, faster: false))
        XCTAssertNotNil(PathData.sanitized(r.path))
    }

    /// 発射台を動かしても、線は画面の同じ場所に残る。離れた場所から始まる軌道も、そのまま遊べる
    func testShiftedPathStartsAwayFromTheEmitter() {
        let q = PathEdit.shift(zig, dx: 50, dy: -20)
        XCTAssertEqual(q[0], -50); XCTAssertEqual(q[1], 20)
        let m = Emitter(t: .custom, x: 0.5, y: 0.3, s: 0, e: 20, i: 1, c: 1, v: 2, r: 0, k: 0, path: q)
        var rng = Mulberry32(seed: 1), out: [Bullet] = []
        Emit.emit(m, shot: 0, cx: 180, cy: 160, px: 180, py: 500, rng: &rng, into: &out)
        XCTAssertEqual(out.count, 1)
        XCTAssertGreaterThan(hypot(out[0].x - 180, out[0].y - 160), 45)
    }
}
