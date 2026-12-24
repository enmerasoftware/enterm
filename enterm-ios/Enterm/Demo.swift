import EntermCore
import Foundation

/// What someone sees before pairing, and what App Review can open without a Mac.
extension PhoneModel {
    /// The same work as the sample conversation, as the program itself shows it.
    static var demoTerminal: String {
        L("\u{1b}[32m●\u{1b}[0m Ürün görsellerini ekrana göre küçültüyorum.\r\n\r\n  Read Checkout.tsx\r\n  Edit ProductImage.tsx\r\n  \u{1b}[32m+14\u{1b}[0m \u{1b}[31m-6\u{1b}[0m\r\n\r\n✻ Çalışıyor… (42s)\r\n\r\n❯ ")
    }

    /// Folder names are never translated on screen, so the samples bring their own for each language.
    private static func folder(_ turkish: String, _ english: String) -> String {
        Loc.isTurkish ? "/Users/demo/Projeler/\(turkish)" : "/Users/demo/Projects/\(english)"
    }

    func startDemo() {
        func session(_ number: UInt32, _ name: String, _ tool: ToolKind, _ folder: String, _ status: SessionStatus, _ activity: String?) -> SessionInfo {
            var info = SessionInfo(id: "demo-\(number)", number: number, name: name, tool: tool, cwd: folder, status: status, startedAt: Date())
            info.lastActivity = activity
            return info
        }
        var waiting = session(1, L("Mağaza"), .claude, Self.folder("magaza", "store"), .needsApproval, "git push origin main")
        waiting.pendingApproval = ApprovalRequest(id: "demo-approval", sessionID: "demo-1", tool: "Bash", summary: "git push origin main", category: .pushDeploy, requestedAt: Date())
        var working = session(2, L("Web Sitesi"), .claude, Self.folder("site", "website"), .running, "Edit CartImage.tsx")
        working.model = "Opus 5.5"
        working.effort = "medium"
        beginDemo(sessions: [waiting, working, session(3, L("Mobil"), .codex, Self.folder("mobil", "mobile"), .idle, L("Testler geçti")), session(4, "Terminal", .terminal, Self.folder("site", "website"), .idle, nil)])
    }

    static func demoAnswer<T: Decodable>(_ call: PhoneCall, as type: T.Type) -> Result<T, PhoneProblem> {
        if call.name == "races" {
            // One race just finished, so the demo shows medals and the winner button.
            var race = Race(task: L("Giriş sayfasına şifre sıfırlama ekle"), root: folder("magaza", "store"), base: "a1b2c3d", testCommand: "swift test")
            var first = RaceEntrant(tool: "codex", title: "Codex", branch: "yaris/sifre-codex", folder: "")
            first.startedAt = Date().addingTimeInterval(-260)
            first.finishedAt = Date().addingTimeInterval(-40)
            first.stat = DiffStat(files: 4, insertions: 132, deletions: 9)
            first.tests = .passed
            var second = RaceEntrant(tool: "claude", title: "Claude Code", branch: "yaris/sifre-claude", folder: "")
            second.startedAt = first.startedAt
            second.finishedAt = Date().addingTimeInterval(-12)
            second.stat = DiffStat(files: 6, insertions: 188, deletions: 21)
            second.tests = .passed
            second.touchedTests = ["LoginTests.swift"]
            race.entrants = [second, first]
            guard let data = try? JSONEncoder().encode([race]), let value = try? JSONDecoder().decode(T.self, from: data) else {
                return .failure(PhoneProblem(message: "Örnek veri okunamadı."))
            }
            return .success(value)
        }
        guard call.name == "options" else { return .failure(PhoneProblem(message: "Bu bölüm bilgisayar bağlanınca açılır.")) }
        let limit = LimitSnapshot(fiveHour: LimitWindow(usedPercent: 27, resetsAt: Date().addingTimeInterval(9000)),
                                  sevenDay: LimitWindow(usedPercent: 41, resetsAt: Date().addingTimeInterval(4 * 86400)), seenAt: Date())
        let options = PhoneOptions(accounts: [PhoneAccount(id: "system-claude", tool: .claude, name: "Bu Bilgisayar", isAPIKey: false, sessions: 2, limit: limit)],
                                   folders: [], notes: [:], plan: ModelPlan())
        guard let data = try? JSONEncoder().encode(options), let value = try? JSONDecoder().decode(T.self, from: data) else {
            return .failure(PhoneProblem(message: "Örnek veri okunamadı."))
        }
        return .success(value)
    }
}
