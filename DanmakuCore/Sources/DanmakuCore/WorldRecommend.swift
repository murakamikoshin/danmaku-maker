import Foundation

/// 世界のステージ一覧の「おすすめ」(1.5.4)。どの言語のステージから順に読むかを決める。
/// ステージには、作者の端末の言語(先頭2文字。分からない・昔のステージは ja)が lg として保存されている(サーバーの recommend.ts)。
/// 各まとまりの中は、サーバーが付けた点数 rec の高い順
public enum WorldRecommend {
    /// 読むまとまり。`.same` は lg がその言語のもの、`.others` は lg が挙げた言語のどれでもないもの
    public enum Tier: Equatable, Sendable {
        case same(String)
        case others([String])
    }

    /// アプリの画面が対応している言語(先頭2文字)
    public static let supported: Set<String> = ["de", "en", "es", "fr", "ja", "ko", "pt", "ru", "zh"]

    /// 端末の言語(例: "ja-JP", "zh-Hant-TW", "it")から、ステージの lg と同じ形(先頭2文字・小文字)にする。分からなければ英語
    public static func playerLang(_ preferred: String?) -> String {
        let two = String((preferred ?? "").prefix(2)).lowercased()
        return two.count == 2 && two.allSatisfy({ $0 >= "a" && $0 <= "z" }) ? two : "en"
    }

    /// 読む順。同じ言語 →(画面が対応していない言語なら英語)→ それ以外。言語で絞り込まず、順番を変えるだけ(最後に全部が出る)
    public static func tiers(for lang: String) -> [Tier] {
        if supported.contains(lang) { return [.same(lang), .others([lang])] }
        return [.same(lang), .same("en"), .others([lang, "en"])]
    }
}
