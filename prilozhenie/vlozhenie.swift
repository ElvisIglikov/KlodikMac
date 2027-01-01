// Файл для чата Claude. Обычный путь: файл — в буфер обмена, окно Claude вперёд, ⌘V жмёт человек (`skopiruj`). Никаких разрешений не нужно, и Клодик их не просит.
// Если человек сам дал Клодику доступ «Обход защиты системы и приложений» и чат известен по номеру, файл встаёт в поле сам: буфер обмена и пункт меню «Вставить».
// Клавиши не подделываем, Chrome и Claude не меняем. Ничего не отправляет: кнопку жмёт человек.
import AppKit
import UniformTypeIdentifiers

enum Vlozhenie {
    static let ochered = DispatchQueue(label: "vlozhenie", qos: .userInitiated)
    private struct Cel { let pid: pid_t, okno: AXUIElement }
    private static func sv(_ x: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(x, k as CFString, &v) == .success ? v : nil }
    private static func el(_ x: AXUIElement, _ k: String) -> AXUIElement? { sv(x, k).flatMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil } }
    private static func deti(_ x: AXUIElement) -> [AXUIElement] { sv(x, "AXChildren") as? [AXUIElement] ?? [] }
    private static func rol(_ x: AXUIElement) -> String { sv(x, "AXRole") as? String ?? "" }
    private static func zhdi(_ sek: Double, _ da: () -> Bool) -> Bool { let d = CACurrentMediaTime() + sek; repeat { if da() { return true }; usleep(80_000) } while CACurrentMediaTime() < d; return false }
    /// С конца: поле ввода внизу страницы, переписку выше листать незачем. Дольше 4 с не ищет.
    private static func naydi(_ x: AXUIElement, _ da: (AXUIElement) -> Bool) -> AXUIElement? {
        var n = 0; let d = CACurrentMediaTime() + 4
        func idi(_ x: AXUIElement, _ g: Int) -> AXUIElement? { n += 1; if da(x) { return x }; guard n < 20_000, g < 80, CACurrentMediaTime() < d else { return nil }; for c in deti(x).reversed() { if let r = idi(c, g + 1) { return r } }; return nil }
        return idi(x, 0)
    }

    /// Обычный Chrome, а не запущенный программами: у тех своя папка профиля в строке запуска.
    private static func chrome() -> [pid_t] {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.google.Chrome").map(\.processIdentifier).filter { p in
            var m = [CTL_KERN, KERN_PROCARGS2, p], n = 0; guard sysctl(&m, 3, nil, &n, nil, 0) == 0, n > 0 else { return true }
            var b = [UInt8](repeating: 0, count: n); guard sysctl(&m, 3, &b, &n, nil, 0) == 0 else { return true }
            return !String(decoding: b[..<n], as: UTF8.self).contains("--user-data-dir")
        }
    }
    static func hvost(_ s: String) -> String { s.split(separator: "_", maxSplits: 1).last.map(String.init) ?? s }
    private static func adres(_ w: AXUIElement) -> URL? {
        if let t = sv(w, "AXDocument") as? String, let u = URL(string: t) { return u }
        return naydi(w) { rol($0) == "AXWebArea" }.flatMap { sv($0, "AXURL") as? URL }
    }
    private static func eto(_ u: URL?, _ chat: String) -> Bool { guard let l = u?.lastPathComponent, !chat.isEmpty else { return false }; return l == chat || (hvost(l).count > 8 && hvost(l) == hvost(chat)) }

    /// Окно с нужным чатом: сперва Chrome, потом приложение Claude. Чат в другой вкладке — открыть вкладку по имени чата.
    private static func cel(_ chat: String, _ imya: String) -> Cel? {
        guard !chat.isEmpty else { return nil }; let proba = ProcessInfo.processInfo.environment["KLODIK_CHAT_PID"].flatMap { pid_t($0) }
        let vse: [(pid_t, Bool)] = PROBA ? proba.map { [($0, true)] } ?? [] : chrome().map { ($0, true) } + NSRunningApplication.runningApplications(withBundleIdentifier: Duet.claude).map { ($0.processIdentifier, false) }
        for (pid, brauzer) in vse {
            let p = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(p, 2); let okna = sv(p, "AXWindows") as? [AXUIElement] ?? []
            for w in okna where eto(adres(w), chat) { return Cel(pid: pid, okno: w) }
            guard brauzer, imya.count > 3 else { continue }
            for w in okna {
                guard let v = naydi(w, { q in rol(q) == "AXRadioButton" && ["AXDescription", "AXTitle"].contains { (sv(q, $0) as? String ?? "").contains(imya) } }) else { continue }
                AXUIElementPerformAction(v, kAXPressAction as CFString); if zhdi(2, { eto(adres(w), chat) }) { return Cel(pid: pid, okno: w) }
            }
        }
        return nil   // нужный чат не найден по номеру — в чужой не кладём, каким бы одиноким он ни был
    }
    /// Страницу для чтения Chrome и Claude готовят по первому вопросу: сразу пусто — спросить ещё.
    private static func pole(_ w: AXUIElement) -> AXUIElement? {
        var p: AXUIElement?
        _ = zhdi(3) { p = naydi(w) { rol($0) == "AXTextArea" && !Set(sv($0, "AXDOMClassList") as? [String] ?? []).isDisjoint(with: ["ProseMirror", "tiptap"]) }; return p != nil }; return p
    }
    /// Что рядом с полем: сколько раз названо каждое имя и сколько миниатюр. Кнопка без имени файла («Стоп», «Ошибка») — не файл.
    private struct Vid { var nazvano = [String: Int](), miniatyur = 0 }
    private static func velik(_ q: AXUIElement, _ ot: CGFloat) -> Bool { guard let v = sv(q, "AXSize"), CFGetTypeID(v) == AXValueGetTypeID() else { return false }; var s = CGSize.zero; return AXValueGetValue(v as! AXValue, .cgSize, &s) && min(s.width, s.height) >= ot }
    private static func vokrug(_ p: AXUIElement, _ imena: Set<String>) -> Vid {
        var x = p; for i in 0..<4 { guard let r = el(x, "AXParent"), i == 0 || rol(r) != "AXWebArea" else { break }; x = r; if rol(r) == "AXWebArea" { break } }
        var v = Vid(nazvano: Dictionary(uniqueKeysWithValues: imena.map { ($0, 0) })), n = 0
        func idi(_ q: AXUIElement, _ d: Int) {
            n += 1; guard n < 6000, d < 60, !CFEqual(q, p) else { return }   // само поле не в счёт: имя файла мог набрать человек
            let r = rol(q), t = ["AXTitle", "AXDescription", "AXValue"].compactMap { sv(q, $0) as? String }
            for i in imena where t.contains(where: { $0.count <= i.count + 40 && $0.contains(i) }) { v.nazvano[i, default: 0] += 1 }   // длинная фраза с именем — это жалоба на файл, а не он сам
            if r == "AXImage" && velik(q, 28) || ["AXButton", "AXPopUpButton"].contains(r) && velik(q, 44) { v.miniatyur += 1 }
            deti(q).forEach { idi($0, d + 1) }
        }
        idi(x, 0); return v
    }
    private static func kartinka(_ u: URL) -> Bool { UTType(filenameExtension: u.pathExtension)?.conforms(to: .image) == true }
    /// Какие из файлов уже в поле, если сравнить с тем, что было до вставки: по имени, а картинки — ещё и по новым миниатюрам.
    private static func vstali(_ f: [URL], _ s: Vid, _ bylo: Vid) -> Set<URL> {
        let poImeni = f.filter { s.nazvano[$0.lastPathComponent, default: 0] > bylo.nazvano[$0.lastPathComponent, default: 0] }, bez = f.filter { !poImeni.contains($0) && kartinka($0) }
        return Set(poImeni).union(!bez.isEmpty && s.miniatyur - bylo.miniatyur >= f.filter(kartinka).count ? bez : [])
    }
    /// Вставили, а файла не видно: что было в поле до того. Перед повтором сверяемся — вдруг встал позже.
    private static var nedozhdalis: (chat: String, bylo: Vid)?
    static func zabud() { ochered.async { nedozhdalis = nil } }

    /// Пункт меню «Вставить»: по ⌘V без других клавиш, на любом языке.
    private static func punkt(_ p: AXUIElement) -> AXUIElement? {
        guard let m = el(p, "AXMenuBar") else { return nil }
        for r in deti(m).dropFirst().prefix(5) { for i in deti(r).flatMap(deti) where (sv(i, "AXMenuItemCmdChar") as? String)?.uppercased() == "V" && sv(i, "AXMenuItemCmdModifiers") as? Int == 0 { return i } }
        return nil
    }

    /// Буфер обмена; проба пишет только в свой, настоящий не трогает.
    static let bufer: NSPasteboard = PROBA ? NSPasteboard(name: .init(ProcessInfo.processInfo.environment["KLODIK_BUFER"] ?? "klodik.proba.bufer.\(getpid())")) : .general
    private static func negodny(_ f: [URL]) -> String? {
        guard f.allSatisfy({ FileManager.default.isReadableFile(atPath: $0.path) }) else { return "Файл не открывается: его убрали или он закрыт." }
        return f.allSatisfy { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true } ? nil : "Папку чат не берёт — брось файлы из неё."
    }
    /// Доступа нет: файлы — в буфер обмена, как «Скопировать» в Finder. Прежний буфер не читаем: macOS спросила бы разрешение. nomer — чей сейчас буфер, наш или уже нет.
    static func skopiruj(_ f: [URL]) -> (nomer: Int, beda: String?) {
        if let b = negodny(f) { return (0, b) }; bufer.clearContents()
        return bufer.writeObjects(f as [NSURL]) ? (bufer.changeCount, nil) : (0, "Буфер обмена занят — нажми «Вставить» ещё раз.")
    }
    /// Окно Claude вперёд — как щелчок по его значку в Доке. Не запущен — не запускаем.
    static func claudeVpered() {
        guard !PROBA, let a = NSRunningApplication.runningApplications(withBundleIdentifier: Duet.claude).first, !a.isActive, let u = a.bundleURL else { return }
        NSWorkspace.shared.openApplication(at: u, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Что встало и, если встало не всё, причина словами; файлы на месте, оставшиеся можно вставить ещё раз.
    static func vstav(_ vse: [URL], chat: String, imya: String) -> (vstali: Set<URL>, beda: String?) {
        func ne(_ p: String, _ s: Set<URL> = []) -> (vstali: Set<URL>, beda: String?) { (s, p) }
        guard !chat.isEmpty else { return ne("Не знаю, в какой чат класть: главный ещё не назван. Подожди немного и нажми «Вставить».") }
        if let b = negodny(vse) { return ne(b) }
        guard let c = cel(chat, imya) else { return ne("Чат не открыт на экране. Открой его и нажми «Вставить».") }
        guard let pl = pole(c.okno) else { return ne("Не вижу поле ввода в чате. Нажми «Вставить» ещё раз.") }
        let p = AXUIElementCreateApplication(c.pid), imena = Set(vse.map(\.lastPathComponent)); AXUIElementSetMessagingTimeout(p, 2)
        var do_ = vokrug(pl, imena), uzhe = Set<URL>()
        if let n = nedozhdalis, n.chat == chat {   // в прошлый раз не дождались: мог встать позже — второй раз не вставляем
            let b = Vid(nazvano: do_.nazvano.merging(n.bylo.nazvano) { _, togda in togda }, miniatyur: n.bylo.miniatyur)   // имён, которых тогда не ждали, сверяем с нынешним видом
            _ = zhdi(1) { uzhe = vstali(vse, vokrug(pl, imena), b); return uzhe.count == Set(vse).count }
            if uzhe.count == Set(vse).count { nedozhdalis = nil; vpered(c, p); return (uzhe, nil) }; do_ = vokrug(pl, imena)
        }
        let f = vse.filter { !uzhe.contains($0) }
        guard let v = punkt(p) else { return ne("Чат не дал вставить. Перетащи файл прямо в его поле.", uzhe) }
        vpered(c, p); AXUIElementSetAttributeValue(pl, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        guard zhdi(1.5, { sv(pl, kAXFocusedAttribute) as? Bool == true }) else { return ne("Поле чата не приняло курсор. Щёлкни в него и нажми «Вставить».", uzhe) }
        // Прежний буфер вернём, чем бы ни кончилось, если macOS даёт читать его без вопроса
        let b = bufer, mozhno: Bool; if #available(macOS 15.4, *) { mozhno = b.accessBehavior == .alwaysAllow } else { mozhno = true }
        let bylo = !mozhno ? [] : (b.pasteboardItems ?? []).map { i -> NSPasteboardItem in let n = NSPasteboardItem(); for t in i.types { if let d = i.data(forType: t) { n.setData(d, forType: t) } }; return n }
        b.clearContents(); guard b.writeObjects(f as [NSURL]) else { b.writeObjects(bylo); return ne("Буфер обмена занят — нажми «Вставить» ещё раз.", uzhe) }; let nomer = b.changeCount
        func vernut() { guard mozhno, b.changeCount == nomer else { return }; b.clearContents(); if !bylo.isEmpty { b.writeObjects(bylo) } }   // за это время скопировал другое — не трогаем
        guard zhdi(2, { sv(v, "AXEnabled") as? Bool == true }), AXUIElementPerformAction(v, kAXPressAction as CFString) == .success else { vernut(); return ne("Чат не дал вставить. Щёлкни в его поле и нажми «Вставить».", uzhe) }
        var teper = Set<URL>(); let vse_ = Set(f)
        guard zhdi(10, { teper = vstali(f, vokrug(pl, imena), do_); return teper.count == vse_.count }) else {
            vernut(); nedozhdalis = (chat, do_); return ne("Не вижу файл в поле. Посмотри сам: нет его — нажми «Вставить».", uzhe.union(teper))
        }
        usleep(400_000); vernut(); nedozhdalis = nil; return (uzhe.union(teper), nil)
    }
    /// Дальше отправлять ему — чат впереди.
    private static func vpered(_ c: Cel, _ p: AXUIElement) {
        AXUIElementPerformAction(c.okno, kAXRaiseAction as CFString); AXUIElementSetAttributeValue(c.okno, kAXMainAttribute as CFString, kCFBooleanTrue)
        if !NEVIDIMO || ProcessInfo.processInfo.environment["KLODIK_VPERED"] == "1" { AXUIElementSetAttributeValue(p, kAXFrontmostAttribute as CFString, kCFBooleanTrue) }
    }
}

/// Приём броска на Клодика: файлы из Finder, картинка из браузера, обещанный файл из «Фото» и «Почты».
enum Brosok {
    static let vidy: [NSPasteboard.PasteboardType] = [.fileURL, .png, .tiff] + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) }
    static var papkaBroska: URL { URL(fileURLWithPath: papka + "/brosok", isDirectory: true) }
    static func goditsya(_ b: NSPasteboard) -> Bool { b.availableType(from: vidy) != nil }
    /// Картинки без файла кладём в свою папку; через сутки она чистится.
    static func ubrat() { let m = FileManager.default; for f in (try? m.contentsOfDirectory(at: papkaBroska, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where ((try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .now) < Date(timeIntervalSinceNow: -86400) { try? m.removeItem(at: f) } }
    static func vzyat(_ b: NSPasteboard, _ gotovo: @escaping ([URL], String?) -> Void) {
        if let u = b.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !u.isEmpty { return gotovo(u.map { ($0 as NSURL).filePathURL ?? $0 }, nil) }
        ubrat(); let d = papkaBroska.appendingPathComponent(UUID().uuidString.prefix(8).lowercased(), isDirectory: true)   // своя папка на бросок: одинаковые имена не спорят
        do { try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) } catch { return gotovo([], "Не могу сохранить файл — хватает ли места на диске?") }
        if let o = b.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver], !o.isEmpty {
            let q = OperationQueue(), z = NSLock(); var u = [URL](), ost = o.reduce(0) { $0 + max(1, $1.fileNames.count) }, otdal = false; q.maxConcurrentOperationCount = 1
            func otdaj() { guard !otdal else { return }; otdal = true; let r = z.withLock { u }; gotovo(r, r.isEmpty ? "Программа не отдала файл. Сохрани его и брось из Finder." : nil) }
            for r in o { r.receivePromisedFiles(atDestination: d, operationQueue: q) { f, e in let vse = z.withLock { if e == nil { u.append(f) }; ost -= 1; return ost <= 0 }; if vse { DispatchQueue.main.async(execute: otdaj) } } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: otdaj); return
        }
        var png = b.data(forType: .png); if png == nil, let t = b.data(forType: .tiff), let r = NSBitmapImageRep(data: t) { png = r.representation(using: .png, properties: [:]) }
        let c = DateFormatter(); c.dateFormat = "HH-mm-ss"; let f = d.appendingPathComponent("Картинка \(c.string(from: .now)).png")
        guard let png, (try? png.write(to: f)) != nil else { return gotovo([], "Это не файл и не картинка.") }; gotovo([f], nil)
    }
}
