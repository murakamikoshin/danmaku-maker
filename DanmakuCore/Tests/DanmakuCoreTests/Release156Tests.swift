import XCTest
@testable import DanmakuCore

/// 1.5.6: ボスの「動かない」(キャラクターのボスが、その場でゆれていた)
final class Release156Tests: XCTestCase {
    func testContentLevel() { XCTAssertGreaterThanOrEqual(DanmakuConfig.contentLevel, 13) }   // いまの値は Release160Tests

    func testStillMoveExists() {
        XCTAssertEqual(Simulation.stillMove, 11)
        XCTAssertGreaterThanOrEqual(Simulation.bossMoveCount, 12)   // 1.6.0 で「自機を追う」(12)が増えた
    }

    func testStillShapeBossMatchesMoveZero() {
        for t in stride(from: 0.0, to: 30, by: 0.37) {
            XCTAssertEqual(Simulation.bossPoint(move: 11, t: t), Simulation.bossPoint(move: 0, t: t))
        }
    }

    func testCharacterBossDoesNotMoveWithStill() {
        for c in BossCharacter.allCases {
            let first = Simulation.bossPosition(character: c, move: 11, homeDX: 0, homeDY: 0, t: 0)
            for t in stride(from: 0.0, to: 30, by: 0.41) {
                XCTAssertEqual(Simulation.bossPosition(character: c, move: 11, homeDX: 0, homeDY: 0, t: t), first, "\(c) t=\(t)")
            }
            // 位置の指定も、そのまま効く(止まったまま)
            let shifted = Simulation.bossPosition(character: c, move: 11, homeDX: 40, homeDY: 20, t: 5)
            XCTAssertEqual(shifted.x, first.x + 40, accuracy: 1e-9)
        }
    }

    func testCharacterBossMoveZeroStillSways() {
        // これまでのステージ(0)は、これまで通りゆれる(記録やランキングが変わらないように)
        let a = Simulation.bossPosition(character: .fallenAngel, move: 0, homeDX: 0, homeDY: 0, t: 0)
        let b = Simulation.bossPosition(character: .fallenAngel, move: 0, homeDX: 0, homeDY: 0, t: 3)
        XCTAssertNotEqual(a, b)
    }

    func testSanitizeKeepsStill() {
        XCTAssertEqual(Wave.sanitizedPhaseMoves([0, 11], phases: 2, base: 0), [0, 11])
    }
}
