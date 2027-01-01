// Что Клод говорит на звонке в Duet прямо сейчас. Слова и надпись «Claude говорит» берём с окна Duet там, где уже дан «Обход защиты системы и приложений»; без него этих слов просто нет.
// Звук не слушаем: рот открывается на гласных того текста, что сейчас звучит. Слова живут только на экране: ни в файл, ни в сеть.
import AppKit

enum Stadiya: String { case govorit, slushaet, dumaet, inoe }

struct Vzglyad { var stadiya: Stadiya?, klyuch = "", tekst = "", svezh = false, uzlov = 0, chat = false }

/// Глаза: одно чтение окна Duet. Только с очереди Duet.ochered.
enum Chtec {
    /// Надписи Duet на всех его языках — из самой программы: обновится или сменит язык — не сломается.
    static let slova: [String: Stadiya] = {
        var r = ["Claude говорит": Stadiya.govorit, "Слушаю": .slushaet, "Выполнение запроса…": .dumaet]
        let kl: [String: Stadiya] = ["speaking": .govorit, "listening": .slushaet, "working": .dumaet, "sent": .dumaet, "connecting": .inoe, "reconnecting": .inoe, "paused": .inoe, "paused_short": .inoe, "muted": .slushaet, "muted_short": .slushaet, "muted_desktop": .slushaet]
        guard let res = Duet.app?.bundleURL?.appendingPathComponent("Contents/Resources") else { return r }
        for b in ["AiboVoiceFeature", "AiboConversation"] {
            guard let d = try? Data(contentsOf: res.appendingPathComponent("AiboPackage_\(b).bundle/Contents/Resources/Localizable.loctable")), let o = try? PropertyListSerialization.propertyList(from: d, format: nil) as? [String: Any] else { continue }
            for (_, t) in o { if let t = t as? [String: Any] { for (k, s) in kl { if let x = t["aibo_voice_call_status_" + k] as? String, !x.isEmpty { r[x] = s } } } }
        }
        return r
    }()
    private struct Uzel { var rol = "", id = "", znach = "", opis = "", zag = "", ramka = CGRect.zero, deti = [AXUIElement]() }
    private static let polya = ["AXRole", "AXIdentifier", "AXValue", "AXDescription", "AXTitle", "AXFrame", "AXChildren"] as CFArray
    private static func uzel(_ x: AXUIElement) -> Uzel? {
        var a: CFArray?; guard AXUIElementCopyMultipleAttributeValues(x, polya, AXCopyMultipleAttributeOptions(rawValue: 0), &a) == .success, let v = a as? [AnyObject], v.count == 7 else { return nil }
        var u = Uzel(); u.rol = v[0] as? String ?? ""; u.id = v[1] as? String ?? ""; u.znach = v[2] as? String ?? ""; u.opis = v[3] as? String ?? ""; u.zag = v[4] as? String ?? ""
        if CFGetTypeID(v[5]) == AXValueGetTypeID() { AXValueGetValue(v[5] as! AXValue, .cgRect, &u.ramka) }; u.deti = v[6] as? [AXUIElement] ?? []; return u
    }
    static func vzglyad() -> Vzglyad? {
        guard Duet.dostup, let a = Duet.app else { return nil }
        let p = AXUIElementCreateApplication(a.processIdentifier); AXUIElementSetMessagingTimeout(p, 0.7); var okna = [AXUIElement](); for k in ["AXWindows", "AXChildren"] { var x: CFTypeRef?; if AXUIElementCopyAttributeValue(p, k as CFString, &x) == .success, let l = x as? [AXUIElement] { for o in l where !okna.contains(where: { CFEqual($0, o) }) { okna.append(o) } } }
        var r = Vzglyad()
        func idi(_ x: AXUIElement, _ d: Int) {
            guard d < 30, r.uzlov < 600, let u = uzel(x) else { return }; r.uzlov += 1; if u.rol == "AXMenuBar" || u.rol == "AXApplication" { return }
            for s in [u.znach, u.opis, u.zag] where !s.isEmpty && s.count < 80 { if let q = slova[s.trimmingCharacters(in: .whitespacesAndNewlines)], r.stadiya == nil || q == .govorit { r.stadiya = q } }
            if u.id == "chat-collection-view" { r.chat = true; let l = u.deti.compactMap(uzel); r.uzlov += l.count; replika(l, &r); for q in l where q.rol != "AXStaticText" { q.deti.forEach { idi($0, d + 2) } } } else { u.deti.forEach { idi($0, d + 1) } }
        }
        okna.forEach { idi($0, 0) }; return r
    }
    /// Последняя реплика Клода: у её начала подпись «Claude, 23:26, 395 из 395», остальные абзацы идут ниже без подписи.
    private static func replika(_ l: [Uzel], _ r: inout Vzglyad) {
        let t = l.filter { $0.rol == "AXStaticText" && !$0.znach.isEmpty }.sorted { $0.ramka.minY < $1.ramka.minY }
        guard let i = t.lastIndex(where: { $0.id != "aibo-user-bubble" && $0.opis.hasPrefix("Claude") }), !t[i...].contains(where: { $0.id == "aibo-user-bubble" }) else { return }   // после неё уже говорил человек — старая
        r.tekst = chisto(t[i...].filter { $0.opis.isEmpty || $0.opis == t[i].opis }.map(\.znach).joined(separator: "\n")); r.klyuch = String(t[i].znach.prefix(24))
        if let q = t[i].opis.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) {
            let c = t[i].opis[q].split(separator: ":").compactMap { Int($0) }, n = Calendar.current.dateComponents([.hour, .minute], from: Date()), d = abs((n.hour! * 60 + n.minute!) - (c[0] * 60 + c[1])); r.svezh = min(d, 1440 - d) <= 2 || min(abs(720 - d), abs(d - 720)) <= 2   // и 12-часовые часы
        } else { r.svezh = true }
    }
    static func chisto(_ s: String) -> String { s.replacingOccurrences(of: #"[•\t\n*_#`]+"#, with: " ", options: .regularExpression).replacingOccurrences(of: " {2,}", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
}

/// Ход речи: какие слова звучат сейчас. Есть надпись «говорит» — по ней начало и конец; нет — по появлению текста и обычной скорости речи.
final class Rech {
    static let slogi: [Character: Double] = ["а": 1, "о": 1, "э": 0.9, "я": 1, "ё": 1, "е": 0.7, "и": 0.5, "ы": 0.6, "у": 0.5, "ю": 0.5, "a": 1, "o": 1, "e": 0.7, "i": 0.5, "u": 0.5, "y": 0.5]
    struct List { var slova: String, konec: Int, dlina: Double, rot: [(Double, Double)] }   // konec — номер буквы, где кончается; rot — когда и насколько открыт
    private(set) var idet = false, list: List?, sinhronno = false          // sinhronno — начало и конец речи видны по Duet
    var temp = 14.5, nabor: ((String) -> Bool) = { $0.count <= 90 }, stalo: (() -> Void)?   // букв в секунду; влезает ли в облачко
    private var bukvy = [Character](), klyuch = "", ot = 0, nachalo = 0.0, sejchas = Stadiya.inoe, smena = 0.0, bazis = false, budil: Timer?, govorilS = 0.0
    var proshlo: Double { CACurrentMediaTime() - nachalo }
    var tekst: String { idet ? list?.slova ?? "" : "" }
    var osnovanie: String { !idet ? "" : sinhronno ? "Duet" : "текст" }

    func konec() { budil?.invalidate(); budil = nil; bukvy = []; klyuch = ""; ot = 0; sinhronno = false; bazis = false; sejchas = .inoe; stop() }
    private func stop() { budil?.invalidate(); if idet || list != nil { idet = false; list = nil; stalo?() } }

    func uvidel(_ v: Vzglyad) {
        let t = CACurrentMediaTime(); if v.stadiya != nil { sinhronno = true }
        let s = v.stadiya ?? .inoe; if s != sejchas { if s == .govorit { govorilS = t }; if sejchas == .govorit { zamer(t - govorilS) }; sejchas = s; smena = t }
        if !bazis { bazis = true; klyuch = v.klyuch; bukvy = Array(v.tekst); ot = sejchas == .govorit ? 0 : bukvy.count }   // разговор начался: прежние реплики уже сказаны
        else if v.chat, !v.tekst.isEmpty, v.svezh {
            let n = Array(v.tekst)
            if v.klyuch != klyuch, !(klyuch.isEmpty == false && v.klyuch.hasPrefix(klyuch)) { klyuch = v.klyuch; bukvy = n; ot = 0; list = nil }
            else if n.count > bukvy.count { let bylo = list?.dlina; klyuch = v.klyuch; bukvy = n; if idet, let b = bylo, let l = sobrat(ot) {
                let bol = l.konec > (list?.konec ?? 0); if bol { if proshlo > b { nachalo = t - b }; list = l } else if proshlo >= b { ot = list!.konec; nachalo = t; list = sobrat(ot) }   // влезло ещё — тот же лист, нет — следующий
                stalo?(); zavedi() } }   // реплика дописывается на ходу
        }
        dalshe(t)
    }
    private func dalshe(_ t: Double) {
        let nado = sinhronno ? (sejchas == .govorit || (idet && t - smena < 0.5)) : (idet || ot < bukvy.count)
        guard nado else { if idet { if let l = list { ot = proshlo >= l.dlina ? l.konec : ot }; stop() } else if sinhronno, sejchas == .slushaet, t - smena > 3 { ot = bukvy.count }; return }
        if !idet || (list == nil && ot < bukvy.count) { idet = true; nachalo = t; list = sobrat(ot); stalo?(); zavedi() }
    }
    private func zavedi() {
        budil?.invalidate(); guard let l = list else { return }
        budil = Timer.scheduledTimer(withTimeInterval: max(0.02, l.dlina - proshlo), repeats: false) { [weak self] _ in
            guard let self, idet, let l = list else { return }
            if l.konec < bukvy.count { ot = l.konec; nachalo = CACurrentMediaTime(); list = sobrat(ot); stalo?(); zavedi() }
            else if !sinhronno { if proshlo < l.dlina + 1.6 { budil = Timer.scheduledTimer(withTimeInterval: 1.7, repeats: false) { [weak self] _ in guard let self, idet, !sinhronno else { return }; ot = list?.konec ?? ot; stop() } } }   // надписи нет: полторы секунды ждём следующих слов, не пришли — договорил
        }
    }
    /// Сказано целиком по надписи Duet — уточняем скорость речи.
    private func zamer(_ sek: Double) { guard sinhronno, sek > 3, bukvy.count > 40 else { return }; let v = Double(ves(bukvy[...])) / sek; if v > 8, v < 24 { temp = temp * 0.6 + v * 0.4 } }
    private func ves(_ s: ArraySlice<Character>) -> Double { s.reduce(0) { $0 + Rech.cena($1) } }
    static func cena(_ c: Character) -> Double { c.isNumber ? 5 : ".!?…".contains(c) ? 5 : ",;:—".contains(c) ? 3 : 1 }
    /// Лист облачка с этой буквы: сколько влезло, лучше до конца фразы.
    private func sobrat(_ ot: Int) -> List? {
        guard ot < bukvy.count else { return nil }; var i = ot, vlezlo = ot, fraza = ot
        while i < bukvy.count {
            var j = i; while j < bukvy.count, bukvy[j] == " " { j += 1 }; while j < bukvy.count, bukvy[j] != " " { j += 1 }
            guard vlezlo == ot || nabor(String(bukvy[ot..<j])) else { break }
            vlezlo = j; if let c = bukvy[..<j].last, ".!?…".contains(c) { fraza = j }; i = j
        }
        if vlezlo < bukvy.count, fraza > ot + (vlezlo - ot) / 2 { vlezlo = fraza }
        var t = 0.0, rot = [(Double, Double)]()
        for c in bukvy[ot..<vlezlo] {
            let d = Rech.cena(c) / temp
            if c.isNumber { rot += [(t, 0.9), (t + d * 0.25, 0.1), (t + d * 0.5, 0.7), (t + d * 0.8, 0.1)] } else if let o = Rech.slogi[Character(c.lowercased())] { rot.append((t, o)) } else if !(rot.last?.1 == 0) { rot.append((t, c.isLetter ? 0.1 : 0)) }
            t += d
        }
        return List(slova: String(bukvy[ot..<vlezlo]).trimmingCharacters(in: .whitespaces), konec: vlezlo, dlina: max(0.4, t), rot: rot)
    }
}

/// Облачко с тем, что Клод сейчас говорит: рядом с Клодиком, до двух строк, щелчки сквозь него.
final class Oblachko {
    static let shirina: CGFloat = 330, shrift = Shrift.nash(15, .medium)
    final class Slova: NSView { var s = ""; override var isFlipped: Bool { true }; override func draw(_: NSRect) { NSAttributedString(string: s, attributes: [.font: Oblachko.shrift, .foregroundColor: NSColor.white]).draw(with: bounds, options: [.usesLineFragmentOrigin, .usesFontLeading]) } }
    let okno = Panel(NSSize(width: 200, height: 40)), t = Slova()
    init() { okno.ignoresMouseEvents = true; okno.hasShadow = false; okno.contentView!.addSubview(t) }
    static func raz(_ s: String) -> NSSize { let r = NSAttributedString(string: s, attributes: [.font: shrift]).boundingRect(with: NSSize(width: shirina, height: 999), options: [.usesLineFragmentOrigin, .usesFontLeading]); return NSSize(width: r.width.rounded(.up) + 6, height: r.height.rounded(.up)) }
    static let dvaRyada = raz("А\nА").height + 1
    static func vlezet(_ s: String) -> Bool { raz(s).height <= dvaRyada }
    func pokazhi(_ s: String, u k: NSRect, na e: NSRect) {
        guard !s.isEmpty else { return okno.orderOut(nil) }
        let r = Oblachko.raz(s), w = r.width + 24, h = r.height + 16; t.s = s; t.needsDisplay = true; t.frame = NSRect(x: 12, y: 8, width: r.width, height: r.height)
        let x = k.maxX + 8 + Oblachko.shirina + 30 <= e.maxX ? k.maxX + 8 : k.minX - 8 - w   // сторона одна на все листы: облачко не прыгает
        okno.setFrame(NSRect(x: max(e.minX + 6, x), y: min(max(k.minY + k.height * 0.62 - h / 2, e.minY + 4), e.maxY - h - 4), width: w, height: h), display: true); okno.contentView!.needsDisplay = true; if !okno.isVisible { okno.orderFrontRegardless() }
    }
}
