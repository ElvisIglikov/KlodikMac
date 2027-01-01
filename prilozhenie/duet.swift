// Чем пульт управляет на самом деле: системный микрофон Мака (CoreAudio, разрешений не нужно) и пункты меню «Чат» приложения Claude Duet
// (только там, где Клодику уже дан «Обход защиты системы и приложений»; сам он его не просит). Звук не слушает и не пишет: спрашивает только «идёт ли» и «выключен ли».
import AppKit
import CoreAudio

enum Zvuk {
    private static func adres(_ s: AudioObjectPropertySelector, _ o: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress { .init(mSelector: s, mScope: o, mElement: kAudioObjectPropertyElementMain) }
    private static func u32(_ o: AudioObjectID, _ s: AudioObjectPropertySelector, _ ob: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? { var a = adres(s, ob), v: UInt32 = 0, n: UInt32 = 4; return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == 0 ? v : nil }
    private static func stroka(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> String { var a = adres(s), v: Unmanaged<CFString>?, n = UInt32(MemoryLayout<CFString?>.size); return withUnsafeMutablePointer(to: &v) { AudioObjectGetPropertyData(o, &a, 0, nil, &n, $0) } == 0 ? (v?.takeRetainedValue() as String? ?? "") : "" }
    static var vhod: AudioObjectID { u32(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultInputDevice) ?? 0 }
    static func imya() -> String { stroka(vhod, kAudioObjectPropertyName) }
    /// nil — у этого микрофона нет системного выключателя.
    static func vyklyuchen() -> Bool? { u32(vhod, kAudioDevicePropertyMute, kAudioObjectPropertyScopeInput).map { $0 != 0 } }
    static func vyklyuchi(_ da: Bool) -> Bool { var a = adres(kAudioDevicePropertyMute, kAudioObjectPropertyScopeInput), v: UInt32 = da ? 1 : 0; return AudioObjectSetPropertyData(vhod, &a, 0, nil, 4, &v) == 0 }
    static func ktoSlushaet() -> Set<String> { kto(kAudioProcessPropertyIsRunningInput) }
    static func vyvodit() -> Bool { !kto(kAudioProcessPropertyIsRunningOutput).isEmpty }
    /// Программы Claude, которые сейчас держат микрофон или выводят звук.
    private static func kto(_ chto: AudioObjectPropertySelector) -> Set<String> {
        let sys = AudioObjectID(kAudioObjectSystemObject); var a = adres(kAudioHardwarePropertyProcessObjectList), n: UInt32 = 0; guard AudioObjectGetPropertyDataSize(sys, &a, 0, nil, &n) == 0, n > 0 else { return [] }
        var l = [AudioObjectID](repeating: 0, count: Int(n) / 4); guard AudioObjectGetPropertyData(sys, &a, 0, nil, &n, &l) == 0 else { return [] }
        return Set(l.prefix(Int(n) / 4).filter { u32($0, chto) == 1 }.map { stroka($0, kAudioProcessPropertyBundleID) }.filter { $0.hasPrefix(Duet.id) || $0.hasPrefix(Duet.claude) })
    }
}

/// Меню Duet: по названиям пунктов видно настоящее состояние, нажатие — то же, что мышью по меню. Окно вперёд не выходит, набор не прерывается.
enum Duet {
    static let id = ProcessInfo.processInfo.environment["KLODIK_DUET"] ?? "com.anthropic.aibo.macOS", claude = "com.anthropic.claudefordesktop"
    static let nachat = ["Поговорить с Claude", "Talk to Claude", "Начать голосовой чат", "Start Voice Conversation", "Start Conversation", "Start Voice Chat"], konec = ["Завершить голосовой чат", "End Conversation"]
    static let mikVykl = ["Выключить микрофон", "Mute Microphone"], mikVkl = ["Включить микрофон", "Unmute Microphone"]
    static let golosVykl = ["Отключить голос Claude", "Turn Off Claude’s Voice"], golosVkl = ["Включить голос Claude", "Turn On Claude’s Voice"]
    static var app: NSRunningApplication? { NSRunningApplication.runningApplications(withBundleIdentifier: id).first }
    /// Дан ли доступ — только посмотреть: окон macOS этот вопрос не показывает. Просить нельзя.
    static var dostup: Bool { !BEZ_DOSTUPA && AXIsProcessTrusted() }
    private static let BEZ_DOSTUPA = PROBA && ProcessInfo.processInfo.environment["KLODIK_BEZ_DOSTUPA"] == "1"   // проба: как на Маке без доступа
    /// Окно Duet на виду. Свёрнуто или закрыто — Duet сам обрывает разговор, и ответ оттуда не прочитать.
    static func naVidu(_ okna: [[String: Any]]) -> Bool { guard let p = app?.processIdentifier else { return false }; return okna.contains { $0[kCGWindowOwnerPID as String] as? pid_t == p && $0[kCGWindowLayer as String] as? Int == 0 && (($0[kCGWindowBounds as String] as? [String: Any])?["Height"] as? Double ?? 0) > 200 } }
    static func okna() -> [[String: Any]] { CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [] }

    struct Punkty {
        var vse = [String: (AXUIElement, Bool)]()   // название → пункт, нажимается ли
        func est(_ i: [String]) -> Bool { i.contains { vse[$0] != nil } }
        func mozhno(_ i: [String]) -> AXUIElement? { i.lazy.compactMap { vse[$0] }.first { $0.1 }?.0 }
    }
    private static func sv(_ x: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(x, k as CFString, &v) == .success ? v : nil }
    private static func deti(_ x: AXUIElement) -> [AXUIElement] { sv(x, "AXChildren") as? [AXUIElement] ?? [] }
    private static let nuzhnye = Set(nachat + konec + mikVykl + mikVkl + golosVykl + golosVkl)
    private static var mesto = -1   // в каком меню нашлось в прошлый раз
    /// nil — нет доступа, Duet закрыт или не отвечает. Только с очереди `ochered`.
    static func punkty() -> Punkty? {
        guard dostup, let a = app else { return nil }
        let p = AXUIElementCreateApplication(a.processIdentifier); AXUIElementSetMessagingTimeout(p, 1)
        guard let b = sv(p, "AXMenuBar"), CFGetTypeID(b) == AXUIElementGetTypeID() else { return nil }
        var r = Punkty(); func vzyat(_ x: AXUIElement) { for q in deti(x).flatMap(deti) { if let t = sv(q, "AXTitle") as? String, nuzhnye.contains(t), r.vse[t]?.1 != true { r.vse[t] = (q, sv(q, "AXEnabled") as? Bool ?? false) } } }
        let m = deti(b as! AXUIElement)
        for i in (m.indices.contains(mesto) ? [mesto] : []) + m.indices.filter({ $0 > 0 && $0 != mesto }) { vzyat(m[i]); if !r.vse.isEmpty { mesto = i; break } }   // 0 — меню Apple
        // Человек ушёл из Duet — «Завершить» живёт только в его значке в строке меню
        if let e = sv(p, "AXExtrasMenuBar"), CFGetTypeID(e) == AXUIElementGetTypeID() { deti(e as! AXUIElement).forEach(vzyat) }
        return r
    }
    static let ochered = DispatchQueue(label: "duet", qos: .userInitiated)
    static func nazhmi(_ i: [String]) -> Bool { guard let p = punkty()?.mozhno(i) else { return false }; return AXUIElementPerformAction(p, kAXPressAction as CFString) == .success }
}

enum Mik { case vkl, vykl, neyasno }

/// То, что есть на самом деле. Неизвестное — nil, а не догадка.
struct Sostoyanie: Equatable {
    var znaem = true, okno = false, slyshitClaude = false   // znaem — Duet отвечает (или закрыт); slyshitClaude — микрофон держит само приложение Claude
    var dostup = false, duetOtkryt = false, razgovor = false, mikMaka: Bool? = nil, mikDuet: Bool? = nil, golos: Bool? = nil, mikImya = ""   // mik… — true, если включён
    /// Идёт разговор, а Duet про микрофон молчит — так и говорим: неясно.
    var mik: Mik { mikMaka == false || mikDuet == false ? .vykl : mikDuet == true || slyshitClaude || !razgovor ? .vkl : .neyasno }
    var yasno: Bool { znaem && mik != .neyasno }
    var znachok: Mik? { mik == .vykl ? .vykl : nil }   // о неизвестном молчим: значок только у точно выключенного
    static func seychas() -> Sostoyanie {
        var s = Sostoyanie(); s.dostup = Duet.dostup; s.duetOtkryt = Duet.app != nil; s.mikMaka = Zvuk.vyklyuchen().map { !$0 }; s.mikImya = Zvuk.imya(); let derzhat = Zvuk.ktoSlushaet(); s.razgovor = !derzhat.isEmpty; s.slyshitClaude = derzhat.contains { $0.hasPrefix(Duet.claude) }
        if let p = Duet.punkty(), !p.vse.isEmpty {
            let idet = p.est(Duet.konec); s.razgovor = idet || s.slyshitClaude
            if idet { s.mikDuet = p.est(Duet.mikVykl) ? true : p.est(Duet.mikVkl) ? false : nil }
            s.golos = p.est(Duet.golosVykl) ? true : p.est(Duet.golosVkl) ? false : nil
        }
        else if s.dostup, s.duetOtkryt { s.znaem = false }
        let okna = Duet.okna(); s.okno = Duet.naVidu(okna)
        return s
    }
}

/// Действия пульта. Каждое ждёт настоящей перемены и возвращает nil или слова, почему не вышло. Не на главном потоке.
enum Delo {
    static func zhdi(_ sek: Double, _ da: () -> Bool) -> Bool { let d = CACurrentMediaTime() + sek; while CACurrentMediaTime() < d { if da() { return true }; usleep(120_000) }; return da() }
    static func mikrofon(_ vkl: Bool) -> String? {
        let s = Sostoyanie.seychas(); if s.mik == (vkl ? .vkl : .vykl) { return nil }
        if vkl {
            if s.mikMaka == false, !Zvuk.vyklyuchi(false) { return "Мак не дал включить микрофон «\(s.mikImya)»" }
            if s.mikDuet == false { _ = Duet.nazhmi(Duet.mikVkl) }
        } else if s.mikDuet == true, Duet.nazhmi(Duet.mikVykl), zhdi(1.5, { Sostoyanie.seychas().mikDuet == false }) { return nil }   // Duet не послушался — выключаем микрофон Мака
        else if s.mikMaka == nil { return "У микрофона «\(s.mikImya)» нет выключателя в macOS" }
        else if !Zvuk.vyklyuchi(true) { return "Мак не дал выключить микрофон «\(s.mikImya)»" }
        return zhdi(2) { (Sostoyanie.seychas().mik == .vykl) != vkl } ? nil : "Микрофон не переключился"
    }
    static func golos(_ vkl: Bool) -> String? {
        guard Duet.dostup else { return "Голос меняется в самом Claude Duet" }
        guard let g = Sostoyanie.seychas().golos else { return "Голос меняется, когда открыт Claude Duet и идёт разговор" }; if g == vkl { return nil }
        guard Duet.nazhmi(vkl ? Duet.golosVkl : Duet.golosVykl) else { return "Claude Duet сейчас не даёт менять голос" }
        return zhdi(2) { Sostoyanie.seychas().golos == vkl } ? nil : "Голос не переключился"
    }
    /// Окно Duet вперёд: закрыт — запустить, свёрнут или без окна — показать.
    static func otkroj() -> String? {
        guard let u = Duet.app?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: Duet.id) else { return "Claude Duet на этом Маке не найден" }
        NSWorkspace.shared.openApplication(at: u, configuration: NSWorkspace.OpenConfiguration()); return zhdi(8) { Duet.naVidu(Duet.okna()) } ? nil : "Окно Claude Duet не открылось"
    }
    static func razgovor(_ vkl: Bool) -> String? {
        if !vkl {
            guard Duet.dostup else { return "Закончи разговор в самом Claude Duet" }
            guard Duet.nazhmi(Duet.konec) else { return "Этот разговор идёт не в Claude Duet, закончить отсюда нельзя" }
            return zhdi(4) { !Sostoyanie.seychas().razgovor } ? nil : "Разговор не закончился"
        }
        if Duet.app == nil || !Duet.naVidu(Duet.okna()) { if let b = otkroj() { return b } }   // без окна на виду разговор оборвётся
        guard Duet.dostup else { DispatchQueue.main.async { _ = Duet.app?.activate() }; return "Открыт Claude Duet: нажми там Control-Command-T" }
        if Zvuk.vyklyuchen() == true { _ = Zvuk.vyklyuchi(false) }
        guard zhdi(6, { Duet.punkty()?.mozhno(Duet.nachat) != nil }) else { return "Claude Duet не даёт начать разговор — открой в нём чат" }
        guard Duet.nazhmi(Duet.nachat) else { return "Не нажалось, попробуй ещё раз" }
        return zhdi(8) { Sostoyanie.seychas().razgovor } ? nil : "Разговор не начался — посмотри в Claude Duet"
    }
}
