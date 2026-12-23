import DanmakuCore
import FirebaseFunctions
import Foundation

enum PublishService {
    /// 投稿して、発行された短縮IDを返す。失敗時は表示用の文言を持つ PublishError
    /// 説明の長さと行数の上限(サーバーの MAX_DESC / MAX_DESC_LINES と同じ)
    static let descMaxLength = 200
    static let descMaxLines = 10

    static func publish(stage: Stage, authorName: String, replay: Replay?, replayMonth: Int = 0, premium: Bool = false, desc: String = "") async throws -> String {
        guard Backend.isAvailable else { throw PublishError(message: L("error.offline")) }
        var payload = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(stage))) as? [String: Any] ?? [:]
        payload["authorName"] = authorName.trimmingCharacters(in: .whitespaces)
        // クリア記録がなければ「URLを知っている人だけ」の投稿(一覧には載らない)
        if let replay { payload["clearReplay"] = replay.encoded(); payload["clearMonth"] = replayMonth } else { payload["unlisted"] = true }
        let d = desc.trimmingCharacters(in: .whitespacesAndNewlines)
        if !d.isEmpty { payload["desc"] = d }   // ステージの説明(なくてもよい)
        payload["termsAccepted"] = true
        payload["premium"] = premium   // 広告削除・永久買い切りパックの購入者は、1日の公開数の上限がない
        payload["lang"] = Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "und"
        do {
            let result = try await Backend.functions.httpsCallable("publishStage").call(payload)
            guard let id = (result.data as? [String: Any])?["id"] as? String else { throw PublishError(message: L("error.publish.generic")) }
            return id
        } catch let e as PublishError {
            throw e
        } catch {
            let ns = error as NSError
            let code = ns.localizedDescription
            let key = "error.publish.\(code)"
            let text = L(key)
            // 同じ中身のステージが既にあるとき、サーバーはその ID を返す(公開はできていたのに通信が切れて送り直した場合など)
            let existing = code == "duplicate" ? ((ns.userInfo[FunctionsErrorDetailsKey] as? [String: Any])?["id"] as? String) : nil
            throw PublishError(message: text == key ? L("error.publish.generic") : text, existingID: existing)
        }
    }
}

extension PublishService {
    /// 投稿したステージの、一覧に出す見せ場の静止画を作って、サーバーに送る(失敗しても投稿はそのまま。一覧は動くプレビューのままになる)
    /// 1.7.0 までのアプリの一覧で使う(1.7.1 からは、どのステージも動くプレビューを出すので、静止画は使わない)
    @MainActor static func uploadPreview(id: String, stage: Stage) async {
        guard Backend.isAvailable, let png = StageStillView.png(for: stage), png.count < 80_000 else { return }
        _ = try? await Backend.functions.httpsCallable("savePreviewImage").call(["stageId": id, "png": png.base64EncodedString(), "v": 2])
    }
}

struct PublishError: LocalizedError {
    let message: String
    /// 同じ中身で既にあるステージの ID(あれば、端末の「投稿済み」の印をその ID で付ける)
    var existingID: String? = nil
    var errorDescription: String? { message }
}

enum StageActions {
    static func toggleLike(id: String) async throws -> (liked: Bool, likes: Int) {
        let r = try await Backend.functions.httpsCallable("toggleLike").call(["stageId": id])
        let d = r.data as? [String: Any] ?? [:]
        return (d["liked"] as? Bool ?? false, (d["likes"] as? NSNumber)?.intValue ?? 0)
    }

    static func report(id: String, reason: String) async throws {
        _ = try await Backend.functions.httpsCallable("reportStage").call(["stageId": id, "reason": reason])
    }
}
