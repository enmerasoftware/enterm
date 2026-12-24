import AppKit
import EntermCore
import WebKit

/// Answers what the phone asks, with the same stores and actions the Mac's screens use.
enum PhoneBridge {
    /// What phones were shown, per session. Apart from the Mac's own dialog, which answers to its number keys.
    private static var limitChoices = ChoiceBook()
    private static var resumeChoices = ChoiceBook()

    /// Shows a phone the choices for a session, and remembers which list that was.
    private static func offer(_ actions: [LimitActions.Action], for number: UInt32, in book: inout ChoiceBook) -> [PhoneChoice] {
        book.offer(actions.map { ChoiceBook.Choice(title: $0.title, run: $0.run) }, for: number)
        return actions.enumerated().map { PhoneChoice(id: $0.offset, title: $0.element.title, note: $0.element.note) }
    }

    static func handle(_ message: WireMessage) {
        guard let id = message.id else { return }
        func answer(_ text: String?, _ error: String? = nil) {
            var reply = WireMessage(op: "appReply")
            reply.id = id
            reply.text = text
            reply.error = error
            AppModel.shared.connection.send(reply)
        }
        func send<T: Encodable>(_ value: T) {
            answer((try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) })
        }
        guard let data = message.text?.data(using: .utf8), let call = try? JSONDecoder().decode(PhoneCall.self, from: data) else {
            answer(nil, "İstek geçersiz.")
            return
        }
        UseCount.shared.note(.phone)
        let model = AppModel.shared
        let info = call.number.flatMap { number in model.sessions.first { $0.number == number } }
        let args = call.args
        switch call.name {
        case "options":
            ToolCatalog.shared.refresh()
            var notes: [String: String] = [:]
            for tool in ToolKind.allCases { notes[tool.rawValue] = ToolCatalog.shared.note(tool) }
            let folders = Array(Set(model.sessions.map { model.displayPath($0.cwd) })).sorted()
            send(PhoneOptions(accounts: accounts(), folders: folders, notes: notes, plan: SettingsStore.shared.settings.defaultPlan))
        case "start":
            start(args, send: send, fail: { answer(nil, $0) })
        case "install":
            guard let tool = args["tool"].flatMap(ToolKind.init(rawValue:)) else { return answer(nil, "Program geçersiz.") }
            InstallToolActions.run(tool)
            send(PhoneNothing())
        case "foundCard":
            guard let number = call.number, let command = args["command"], let card = NotFoundCard.make(number: number, command: command) else {
                return answer(nil, "Bu oturumun yetki kartı yok.")
            }
            send(foundCard(card))
        case "accounts":
            AccountStore.shared.refreshCodex()
            send(accounts())
        case "accountAdd":
            AccountStore.shared.beginLogin(tool: args["tool"] == "codex" ? .codex : .claude, name: args["name"] ?? "")
            send(PhoneNothing())
        case "limitChoices":
            guard let info else { return answer(nil, "Oturum bulunamadı.") }
            send(offer(LimitActions.options(for: info), for: info.number, in: &limitChoices))
        case "limitRun":
            guard let choice = limitChoices.pick(Int(args["index"] ?? "") ?? -1, for: call.number, title: args["title"]) else {
                return answer(nil, "Seçenekler değişti, yeniden açın.")
            }
            limitChoices.forget(call.number)
            choice.run()
            send(PhoneNothing())
        case "changes":
            guard let info else { return answer(nil, "Oturum bulunamadı.") }
            let runner = CommandRunner(remote: model.remotes[info.number], folder: info.cwd)
            DispatchQueue.global(qos: .userInitiated).async {
                let result = changes(runner)
                DispatchQueue.main.async { send(result) }
            }
        case "diff":
            guard let info, let path = args["path"] else { return answer(nil, "Oturum bulunamadı.") }
            let runner = CommandRunner(remote: model.remotes[info.number], folder: info.cwd)
            DispatchQueue.global(qos: .userInitiated).async {
                let tracked = Git.run(["diff", "HEAD", "--", path], runner: runner).output
                let text = tracked.isEmpty ? Git.run(["diff", "--no-index", "--", "/dev/null", path], runner: runner).output : tracked
                // A very large change stays readable on a phone, and on the relay.
                let shown = String(text.prefix(200_000))
                DispatchQueue.main.async { answer(shown) }
            }
        case "browser":
            BrowserCenter.shared.phoneState { send($0) }
        case "browserOpen":
            guard let address = args["address"] else { return answer(nil, "Adres yazılmamış.") }
            BrowserCenter.shared.load(address)
            send(PhoneNothing())
        case "browserControl":
            BrowserCenter.shared.userHasControl = args["on"] == "1"
            send(PhoneNothing())
        case "browserTap":
            BrowserCenter.shared.phoneTap(x: Double(args["x"] ?? "") ?? 0, y: Double(args["y"] ?? "") ?? 0)
            send(PhoneNothing())
        case "browserScroll":
            BrowserCenter.shared.phoneScroll(by: Double(args["by"] ?? "") ?? 0)
            send(PhoneNothing())
        case "browserType":
            BrowserCenter.shared.phoneType(args["text"] ?? "")
            send(PhoneNothing())
        case "links":
            send(LinkStore.shared.links.map { link in
                PhoneLink(id: link.id, fromName: name(link.from), toName: name(link.to), permission: link.permission, bothWays: link.bothWays)
            })
        case "linkAdd":
            guard let source = info, let target = args["to"].flatMap(UInt32.init).flatMap({ number in model.sessions.first { $0.number == number } }),
                  let permission = args["permission"].flatMap(LinkPermission.init(rawValue:)) else { return answer(nil, "Oturum bulunamadı.") }
            LinkStore.shared.add(SessionLink(from: source.id, to: target.id, permission: permission, bothWays: args["both"] == "1"))
            send(PhoneNothing())
        case "linkRemove":
            LinkStore.shared.remove(args["id"] ?? "")
            send(PhoneNothing())
        case "messages":
            guard let info else { return answer(nil, "Oturum bulunamadı.") }
            send(MailBox.all().filter { $0.from == info.id || $0.to == info.id }.suffix(100))
        case "card":
            guard let info else { return answer(nil, "Oturum bulunamadı.") }
            send(PermissionBook.load().card(for: info.id))
        case "cardSet":
            guard let info, let category = args["category"].flatMap(PermissionCategory.init(rawValue:)),
                  let mode = args["mode"].flatMap(PermissionMode.init(rawValue:)) else { return answer(nil, "Seçim geçersiz.") }
            var book = PermissionBook.load()
            var card = book.card(for: info.id)
            card.modes[category] = mode
            book.cards[info.id] = card
            book.save()
            model.connection.send(WireMessage(op: "reloadPermissions"))
            send(card)
        case "team":
            send(TeamStore.shared.team ?? Team())
        case "teamBuild":
            guard let brief = args["brief"], let folder = args["folder"],
                  let data = args["members"]?.data(using: .utf8), let members = try? JSONDecoder().decode([TeamMember].self, from: data) else {
                return answer(nil, "Kadro okunamadı.")
            }
            let path = (folder as NSString).expandingTildeInPath
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else {
                return answer(nil, "Klasör bulunamadı.")
            }
            TeamBuilder.build(brief: brief, folder: path, members: members)
            send(PhoneNothing())
        case "attention":
            send(attention())
        case "queueStart":
            let center = PowerCenter.shared
            guard let item = center.queue.first(where: { $0.id.uuidString == args["id"] }) else { return answer(nil, "Bu iş artık sırada değil.") }
            center.startQueued(force: item)
            send(PhoneNothing())
        case "attentionClear":
            if let number = call.number {
                LimitWatch.shared.failedResumes.remove(number)
                LimitWatch.shared.codexWarnings.remove(number)
            }
            send(PhoneNothing())
            PhoneBridge.tellPhones()
        case "limitReturn":
            if args["go"] == "1" { LimitWatch.shared.returnToStart() } else { LimitWatch.shared.stayHere() }
            send(PhoneNothing())
            PhoneBridge.tellPhones()
        case "resumeChoices":
            guard let number = call.number else { return answer(nil, "Oturum bulunamadı.") }
            send(offer(LimitActions.resumeOptions(for: number), for: number, in: &resumeChoices))
        case "resumeRun":
            guard let choice = resumeChoices.pick(Int(args["index"] ?? "") ?? -1, for: call.number, title: args["title"]) else {
                return answer(nil, "Seçenekler değişti, yeniden açın.")
            }
            resumeChoices.forget(call.number)
            choice.run()
            if let number = call.number { LimitWatch.shared.failedResumes.remove(number) }
            send(PhoneNothing())
            PhoneBridge.tellPhones()
        case "files":
            let path = ((args["path"] ?? "~") as NSString).expandingTildeInPath
            let listing = CommandRunner(remote: nil, folder: NSHomeDirectory()).listing(path)
            guard listing.ok else { return answer(nil, "Klasör okunamadı.") }
            let items = listing.items.filter { !$0.name.hasPrefix(".") }.map { PhoneFileItem(name: $0.name, isDirectory: $0.directory) }
            send(PhoneFiles(path: path, display: model.displayPath(path), items: items))
        case "power":
            // The first reading of usage takes a moment. The answer waits for it rather than showing zero.
            PowerCenter.shared.measureUsage()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { send(power()) }
        case "powerSet":
            let center = PowerCenter.shared
            if let value = args["lowPower"] { center.settings.lowPower = value == "1" }
            if let value = args["cpuLimit"].flatMap(Int.init) { center.settings.cpuLimit = value }
            if let value = args["automatic"] { center.settings.sessionsAutomatic = value == "1" }
            if let value = args["maxSessions"].flatMap(Int.init) { center.settings.maxSessions = max(1, value) }
            send(power())
        case "races":
            // Open races first, then the last few that ended, newest on top.
            let book = RaceCenter.shared.book.races
            send(Array((book.filter { !$0.closed }.reversed() + book.filter(\.closed).reversed()).prefix(8)))
        case "raceMerge":
            guard let id = args["id"], let branch = args["branch"] else { return answer(nil, "Yarış bulunamadı.") }
            if let problem = RaceCenter.shared.merge(id, winner: branch) { return answer(nil, problem) }
            send(PhoneNothing())
        case "raceDrop":
            guard let id = args["id"] else { return answer(nil, "Yarış bulunamadı.") }
            RaceCenter.shared.drop(id)
            send(PhoneNothing())
        case "raceTest":
            guard let id = args["id"] else { return answer(nil, "Yarış bulunamadı.") }
            RaceCenter.shared.test(id, branch: args["branch"])
            send(PhoneNothing())
        default:
            answer(nil, "Bilgisayardaki Enterm bu isteği tanımıyor. Güncelleyin.")
        }
    }

    /// Tells a connected phone to look again. A text also goes out as a notification.
    static func tellPhones(saying text: String? = nil) {
        var message = WireMessage(op: "phoneAttention")
        message.text = text
        AppModel.shared.connection.send(message)
    }

    private static func attention() -> PhoneAttention {
        let watch = LimitWatch.shared
        let queue = PowerCenter.shared.queue.map { item in
            PhoneQueued(id: item.id.uuidString, name: item.spec.name ?? item.spec.tool.title, tool: item.spec.tool, reason: item.reason, command: item.spec.env?["ENTERM_STARTUP"] ?? "",
                        folder: item.spec.cwd.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "")
        }
        return PhoneAttention(limitReturnAccount: watch.pendingReturn?.accountName, limitReturnSession: watch.pendingReturn?.sessionName,
                              resumeFailed: watch.failedResumes.sorted(), codexLimit: watch.codexWarnings.sorted(), queue: queue)
    }

    private static func name(_ sessionID: String) -> String {
        AppModel.shared.sessions.first { $0.id == sessionID }.map { AppModel.shared.name(for: $0) } ?? "Kapalı"
    }

    private static func accounts() -> [PhoneAccount] {
        let model = AppModel.shared
        return AccountStore.shared.accounts.map { account in
            let count = model.sessions.filter { ($0.accountID ?? "system-\($0.tool.rawValue)") == account.id }.count
            return PhoneAccount(id: account.id, tool: account.tool, name: account.name, isAPIKey: account.kind == .apiKey, sessions: count, limit: account.lastLimit)
        }
    }

    private static func power() -> PhonePower {
        let center = PowerCenter.shared
        center.measureUsage()
        return PhonePower(settings: center.settings, effectiveSessions: center.effectiveMaxSessions,
                          enterm: String(format: "%%%.1f · %.0f MB", center.enterm.cpu, center.enterm.memoryMB),
                          agents: String(format: "%%%.1f · %.0f MB", center.agents.cpu, center.agents.memoryMB))
    }

    private static func foundCard(_ card: NotFoundCard) -> PhoneFoundCard {
        let run = NotFoundActions.command(for: card)
        switch card.kind {
        case .notInstalled:
            return PhoneFoundCard(title: card.title, command: run, note: "Komut bilgisayarda, bu terminalde görünür şekilde çalışır.", button: "Bu Terminalde Çalıştır")
        case .notInPath, .inApp:
            return PhoneFoundCard(title: card.title, command: run, note: "Enterm bu kopyayı tam yolla çalıştırır, PATH değişmez.", button: "Buradan Çalıştır")
        case .geminiRejected:
            return PhoneFoundCard(title: card.title, command: run, note: "Kişisel hesaplar için resmi program Antigravity (agy).", button: "agy Çalıştır")
        }
    }

    /// The Mac's own starting path: the shell's PATH, a copy outside it, the account, the plan and the queue.
    private static func start(_ args: [String: String], send: @escaping (PhoneStart) -> Void, fail: @escaping (String) -> Void) {
        let model = AppModel.shared
        let tool = args["tool"].flatMap(ToolKind.init(rawValue:)) ?? .terminal
        let name = args["name"].flatMap { $0.isEmpty ? nil : $0 }
        var folder: String?
        if let text = args["folder"], !text.isEmpty {
            let path = (text as NSString).expandingTildeInPath
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else {
                return fail("Klasör bulunamadı.")
            }
            folder = path
        }
        if tool == .terminal {
            model.create(SessionSpec(name: name, tool: .terminal, cwd: folder ?? NSHomeDirectory(), rows: 30, cols: 100)) { send(PhoneStart(number: $0.number)) }
            return
        }
        if ToolCatalog.shared.isMissing(tool) {
            send(PhoneStart(missingTool: tool))
            return
        }
        var plan = SettingsStore.shared.settings.defaultPlan
        if let value = args["model"], !value.isEmpty { plan.main = value }
        if let value = args["effort"], !value.isEmpty { plan.mainEffort = value }
        let account = args["account"].flatMap { $0.isEmpty || $0.hasPrefix("system-") ? nil : $0 }
        let template = args["template"].flatMap(PermissionTemplate.init(rawValue:))
        let before = PowerCenter.shared.queue.count
        ToolLauncher.start(tool, cwd: folder ?? NSHomeDirectory(), name: name, accountID: account, extraArguments: args["prompt"].flatMap { $0.isEmpty ? nil : NotFoundActions.shellQuote($0) } ?? "", plan: plan, announcesQueue: false) { info in
            if let template {
                var book = PermissionBook.load()
                book.cards[info.id] = template.card
                book.save()
                model.connection.send(WireMessage(op: "reloadPermissions"))
            }
            send(PhoneStart(number: info.number))
        }
        if PowerCenter.shared.queue.count > before { send(PhoneStart(queued: true)) }
        // The launcher may have put up the install card on the Mac after a fresh look at the shell.
        if case .installTool(let missing)? = model.overlay {
            model.overlay = nil
            send(PhoneStart(missingTool: missing))
        }
    }

    private static func changes(_ runner: CommandRunner) -> PhoneChanges {
        guard Git.run(["rev-parse", "--show-toplevel"], runner: runner).ok else {
            return PhoneChanges(isRepository: false, branch: "", files: [])
        }
        let branch = Git.run(["branch", "--show-current"], runner: runner).output.trimmingCharacters(in: .whitespacesAndNewlines)
        var files: [String: PhoneChangedFile] = [:]
        for line in Git.run(["diff", "HEAD", "--numstat"], runner: runner).output.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 2).map(String.init)
            guard parts.count == 3 else { continue }
            files[parts[2]] = PhoneChangedFile(path: parts[2], added: Int(parts[0]) ?? 0, removed: Int(parts[1]) ?? 0, isNew: false)
        }
        for path in Git.run(["ls-files", "--others", "--exclude-standard"], runner: runner).output.split(separator: "\n").map(String.init) {
            let lines = Git.run(["diff", "--no-index", "--numstat", "--", "/dev/null", path], runner: runner).output
            let added = lines.split(separator: "\t").first.flatMap { Int($0) } ?? 0
            files[path] = PhoneChangedFile(path: path, added: added, removed: 0, isNew: true)
        }
        return PhoneChanges(isRepository: true, branch: branch, files: files.values.sorted { $0.path < $1.path })
    }
}

extension BrowserCenter {
    /// The picture is small and comes only when asked. It costs nothing while nobody looks.
    func phoneState(_ done: @escaping (PhoneBrowser) -> Void) {
        let state = { [self] (image: Data?) in
            PhoneBrowser(isOpen: isOpen, address: address, agent: agentName, lastStep: steps.first, userHasControl: userHasControl, failure: failure, image: image)
        }
        guard isOpen, let view = webView else {
            done(state(nil))
            return
        }
        let configuration = WKSnapshotConfiguration()
        configuration.snapshotWidth = 480
        view.takeSnapshot(with: configuration) { image, _ in
            var jpeg: Data?
            if let image, let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.55])
            }
            done(state(jpeg))
        }
    }

    func phoneTap(x: Double, y: Double) {
        guard let view = webView else { return }
        let script = """
        (function(){var w=innerWidth*\(x),h=innerHeight*\(y);var e=document.elementFromPoint(w,h);if(!e)return;e.focus&&e.focus();e.click&&e.click();})()
        """
        view.evaluateJavaScript(script, completionHandler: nil)
    }

    func phoneScroll(by amount: Double) {
        webView?.evaluateJavaScript("window.scrollBy(0, innerHeight*\(amount))", completionHandler: nil)
    }

    func phoneType(_ text: String) {
        guard let data = try? JSONSerialization.data(withJSONObject: [text]) else { return }
        let literal = String(decoding: data, as: UTF8.self).dropFirst().dropLast()
        let script = """
        (function(){var e=document.activeElement;if(!e||!('value' in e))return;var p=e.tagName==='TEXTAREA'?HTMLTextAreaElement.prototype:HTMLInputElement.prototype;var d=Object.getOwnPropertyDescriptor(p,'value');if(d&&d.set)d.set.call(e,\(literal));else e.value=\(literal);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}));})()
        """
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }
}
