// Клодик: человечек поверх всех окон и канал с чатом. Щелчок — настройки (есть команда звонка — позвонить); тащить — мышью; бросил файл — он в буфере обмена для чата. Место, размер и прозрачность помнит.
// Лицо присылает zhurnal.py одним словом; идёт ли разговор и включён ли микрофон, смотрит сам. Звук не слушает и не пишет, экран не снимает.
//   klodik ПАПКА_СОСТОЯНИЯ          служба local.klodik; KLODIK_PROBA=1 — проверка: по связи можно нажимать и снимать свои окна
import AppKit
import Carbon.HIToolbox

let D = CommandLine.arguments
guard D.count > 1 else { print("klodik ПАПКА_СОСТОЯНИЯ"); exit(2) }
let papka = D[1], PROBA = ProcessInfo.processInfo.environment["KLODIK_PROBA"] == "1"
let NEVIDIMO = PROBA && ProcessInfo.processInfo.environment["KLODIK_NEVIDIMO"] == "1"   // проба на чужом занятом экране: окна прозрачны и сквозные, Esc и звук не трогаем, снимки — «kadr»

func chitaj(_ f: String) -> [String: Any] { (try? Data(contentsOf: URL(fileURLWithPath: papka + "/" + f))).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:] }
func pishi(_ f: String, _ d: [String: Any]) { if let j = try? JSONSerialization.data(withJSONObject: d, options: .sortedKeys) { try? j.write(to: URL(fileURLWithPath: papka + "/" + f), options: .atomic) } }

/// Ловит мышь на самом Клодике. Сдвиг меньше 4 точек — щелчок, больше — перетаскивание; держал дольше 0,4 с — передумал.
final class Ruka: NSView {
    weak var k: Klodik?; var nach = NSPoint.zero, okn = NSPoint.zero, nazhata = false, kogda = 0.0
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { guard let k else { return nil }; return k.telo.insetBy(dx: -4, dy: -4).contains(p) || (!k.f.znachok.isHidden && k.znachokRamka.contains(p)) ? self : nil }
    private func naEkrane(_ e: NSEvent) -> NSPoint { window!.convertPoint(toScreen: e.locationInWindow) }
    override func mouseDown(with e: NSEvent) { nazhata = true; kogda = CACurrentMediaTime(); nach = naEkrane(e); okn = window!.frame.origin; k?.podskazka.uberi() }
    override func mouseDragged(with e: NSEvent) {
        let m = naEkrane(e), dx = m.x - nach.x, dy = m.y - nach.y; guard nazhata, let k, k.tashat || hypot(dx, dy) >= 4 else { return }
        k.tashat = true; window?.setFrameOrigin(NSPoint(x: okn.x + dx, y: okn.y + dy)); k.pultRyadom(); k.slovaRyadom(); k.kanalRyadom()
    }
    override func mouseUp(with _: NSEvent) { guard nazhata, let k else { return }; nazhata = false; if k.tashat { k.postavlen() } else if CACurrentMediaTime() - kogda < 0.4 { k.shchelchok() } }
    override func rightMouseDown(with _: NSEvent) { k?.pultVklVykl() }
    override func updateTrackingAreas() { super.updateTrackingAreas(); trackingAreas.forEach(removeTrackingArea); if let k { addTrackingArea(NSTrackingArea(rect: k.telo, options: [.mouseEnteredAndExited, .activeAlways], owner: self)) } }
    override func mouseEntered(with _: NSEvent) { k?.navel(true) }
    override func mouseExited(with _: NSEvent) { k?.navel(false) }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { k?.kanal.zvonki == true ? (k!.kanal.z.idet ? "Клодик: выключить или включить микрофон" : "Клодик: позвонить Claude") : "Клодик: пульт разговора" }
    override func accessibilityPerformPress() -> Bool { k?.shchelchok(); return true }
    // Файл или картинка — в поле чата
    override func draggingEntered(_ i: NSDraggingInfo) -> NSDragOperation { guard let k, Brosok.goditsya(i.draggingPasteboard) else { return [] }; k.nadBroskom = true; return .copy }
    override func draggingExited(_: NSDraggingInfo?) { k?.nadBroskom = false }
    override func draggingEnded(_: NSDraggingInfo) { k?.nadBroskom = false }
    override func performDragOperation(_ i: NSDraggingInfo) -> Bool { guard let k, Brosok.goditsya(i.draggingPasteboard) else { return false }; k.pojmal(i.draggingPasteboard); return true }
}

final class Klodik: NSObject, NSApplicationDelegate {
    let okno = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false), ruka = Ruka(), f = Figura(), pult = Pult(), podskazka = Podskazka(), oblachko = Oblachko(), rech = Rech(), mikser = Mikser(), golosa = Golosa(), kanal = Kanal()
    lazy var kv: KanalVid = Oblako(kanal); lazy var doroga = Doroga(self); var nastroj = Nastroj.pokoj, otvetBylId = "", gotovoDo = 0.0
    var nadBroskom = false { didSet { if nadBroskom != oldValue { lico(); kv.nadBroskom = nadBroskom } } }
    var rost = Klodik.ROST, neprozr = 1.0, spokojno = false, slovaVidno = true   // настройки: высота Клодика в точках, видимость 0,2–1, тихий вид, слова рядом
    var s = Sostoyanie(), ot5 = "pokoj", ot5Kogda = 0.0, ot5Smena = CACurrentMediaTime(), tashat = false, zanyat = false, navedeno = false
    var takt: Timer?, bedaDo = 0.0, stoit = false, zapisano = "", ekrany = [String](), esc: EventHotKeyRef?

    static let ROST = 44.0, PREDEL = 32.0...110.0   // 44 — каким был до пульта; выбранный рост важнее, в файле он и с отметкой «vid», и без неё
    var chitayu = false, yasnoKogda = CACurrentMediaTime(), sprosil = 0.0, znaet = 0, slovDo = 0.0, probaTekst = "", mimo: Any?, rotTaimer: Timer?, slyshno = 0.0, chasy: Timer?, vzglyad: Vzglyad?
    var razovaya: Scenka?, probaScenka: Scenka?, rabotaS = 0.0, krugChego = "", krugNomer = 0, krugDo = 0.0, pauza = false, krugBudil: Timer?, idet = false
    var krupno = false   // в звонке и за работой Клодик подрастает
    var m: CGFloat { (krupno ? max(rost, min(rost * 1.4, Mera.rostVZvonke)) : rost) / Figura.TELO.height }
    var telo: CGRect { CGRect(x: Figura.TELO.minX * m, y: Figura.TELO.minY * m, width: Figura.TELO.width * m, height: Figura.TELO.height * m) }
    var znachokNaZverke: Mik? { kanal.est && !duetskij && kanal.z.idet ? nil : v.znachok }   // на звонке о микрофоне говорит блок рядом: второй значок лишний
    var znachokRamka: CGRect { let b = f.znachok.bounds.width * m, c = f.znachok.position; return CGRect(x: c.x * m - b / 2, y: c.y * m - b / 2, width: b, height: b) }
    var dolyaRosta: Double { (rost - Klodik.PREDEL.lowerBound) / (Klodik.PREDEL.upperBound - Klodik.PREDEL.lowerBound) }
    var naEkrane: CGRect { telo.offsetBy(dx: okno.frame.minX, dy: okno.frame.minY) }

    func applicationDidFinishLaunching(_: Notification) {
        let n = chitaj("nastrojki.json"); rost = min(max(n["rost"] as? Double ?? rost, Klodik.PREDEL.lowerBound), Klodik.PREDEL.upperBound); neprozr = min(max(n["vidno"] as? Double ?? 1, 0.2), 1); spokojno = n["spokojno"] as? Bool ?? false; Mera.bukvy = min(max(n["bukvy"] as? Double ?? 24, 18), 34); slovaVidno = n["slova"] as? Bool ?? true; znaet = n["znaet"] as? Int ?? 0
        mikser.klod = n["klod"] as? Double ?? 1; mikser.ostalnoe = n["ostalnoe"] as? Double ?? 1; mikser.golos = Usilenie.Golos(rawValue: n["golos"] as? Int ?? 0) ?? .obychnyj
        okno.isOpaque = false; okno.backgroundColor = .clear; okno.hasShadow = false; okno.hidesOnDeactivate = false; okno.animationBehavior = .none; okno.becomesKeyOnlyIfNeeded = true
        okno.level = NSWindow.Level(NSWindow.Level.screenSaver.rawValue + 1); okno.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        ruka.k = self; ruka.wantsLayer = true; okno.contentView = ruka; ruka.layer?.addSublayer(f.koren); f.klod.opacity = Float(neprozr); f.scena.sloj.opacity = Float(neprozr); f.scena.konchilas = { [weak self] in self?.razovaya = nil; self?.scenka() }; tiho(); razmesti()
        ekrany = vseEkrany()
        // Монитор подключили, отключили, передвинули, проснулись — встать заново
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in guard let self, ekrany != vseEkrany() else { return }; ekrany = vseEkrany(); pereezd() }
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.pereezd() }
        ws.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.tiho() }
        // Ушёл в другую программу или на другой стол — пульт закрыт, Esc снова их. Пока Клодик сам делает дело, пульт ждёт
        for n in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] { ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in guard let self, pult.otkryt, !zanyat, !NEVIDIMO else { return }; pultZakryt() } }
        rech.nabor = Oblachko.vlezet; rech.stalo = { [weak self] in guard let self else { return }; slovaRyadom(); lico(); if f.vid == .govorit { rotIdet() } }
        if NEVIDIMO { for w in [okno, pult.okno, podskazka.okno, oblachko.okno] + kv.okna { w.alphaValue = 0; w.hasShadow = false; w.ignoresMouseEvents = true } }
        svyazhiPult(); svyazhiKanal(); escLovit(); svyaz(papka + "/svjaz.sock"); tik()
    }

    // MARK: место
    /// Какие мониторы и где. macOS шлёт «экраны изменились» и по сто раз в секунду, пока плавно меняется яркость: перетаскивание от этого обрываться не должно.
    func vseEkrany() -> [String] { NSScreen.screens.map { "\(klyuch($0)) \($0.frame)" } }
    func klyuch(_ s: NSScreen) -> String {
        let n = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        return CGDisplayCreateUUIDFromDisplayID(n).map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String } ?? "\(n)"
    }
    /// Экран, где поставили; его нет — внешний, нет и внешнего — встроенный.
    func ekran() -> NSScreen? {
        let vse = NSScreen.screens, k = chitaj("mesto.json")["ekran"] as? String
        return vse.first { klyuch($0) == k } ?? vse.first { CGDisplayIsBuiltin(($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0) == 0 } ?? vse.first
    }
    /// Сразу и ещё раз через 1,5 с: macOS сама двигает окна, пока мониторы перестраиваются.
    func pereezd() { if tashat { tashat = false; ruka.nazhata = false }; doroga.zabud(); podskazka.uberi(); razmesti(); DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.razmesti() } }
    /// Место — доля свободного хода по своему экрану: экрана нет — то же место на оставшемся, вернулся — обратно.
    func razmesti() {
        guard !tashat, let e = ekran()?.frame, let p = doma() else { return }; let q = Figura.ZAPAS, dx = kanal.est ? doroga.otstup : 0
        CATransaction.begin(); CATransaction.setDisableActions(true); f.masshtab(m, 2); CATransaction.commit()
        okno.setFrame(CGRect(x: min(max(p.x + dx, e.minX - q.minX * m), e.maxX - q.maxX * m), y: p.y, width: Figura.OKNO.width * m, height: Figura.OKNO.height * m), display: true)
        okno.orderFrontRegardless(); ruka.updateTrackingAreas(); f.mikrofon(znachokNaZverke, m); pultRyadom(); slovaRyadom(); kanalRyadom()
    }
    /// Где его окну стоять, если никто не мешает. Значок, пузырьки и дуги тоже остаются на экране.
    func doma() -> CGPoint? {
        guard let e = ekran()?.frame else { return nil }; let z = chitaj("mesto.json"), t = telo, x = z["x"] as? Double ?? 0.006, y = z["y"] as? Double ?? 0.004, q = Figura.ZAPAS
        return CGPoint(x: min(max(e.minX + x * (e.width - t.width) - t.minX, e.minX - q.minX * m), e.maxX - q.maxX * m), y: min(max(e.minY + y * (e.height - t.height) - t.minY, e.minY - q.minY * m), e.maxY - q.maxY * m))
    }
    /// Отпустили: целиком на экран, где он больше всего, и запомнить.
    func postavlen() {
        tashat = false; doroga.zabud(); let t = naEkrane
        func skolko(_ s: NSScreen) -> CGFloat { let i = s.frame.intersection(t); return i.isNull ? -hypot(s.frame.midX - t.midX, s.frame.midY - t.midY) : i.width * i.height }
        guard let s = NSScreen.screens.max(by: { skolko($0) < skolko($1) }) else { return }; let e = s.frame
        let x = min(max(t.minX, e.minX), e.maxX - t.width), y = min(max(t.minY, e.minY), e.maxY - t.height)
        pishi("mesto.json", ["ekran": klyuch(s), "x": Double((x - e.minX) / max(1, e.width - t.width)), "y": Double((y - e.minY) / max(1, e.height - t.height))]); dojti(x - t.minX, y - t.minY)
    }
    /// Отпустили за краем экрана — возвращается на место шагом, 160 точек в секунду, не дольше полутора секунд. Не трогает сохранённое.
    func dojti(_ dx: CGFloat, _ dy: CGFloat, skorost: Double = 160, predel: Double = 1.5) {
        let d = hypot(dx, dy); guard d > 6, !f.tiho, !NEVIDIMO || PROBA else { return razmesti() }; let n = okno.frame.origin, t0 = CACurrentMediaTime(), sek = min(predel, max(0.3, d / skorost)); idet = true; f.scena.nalevo = dx < 0; scenka()
        Timer.scheduledTimer(withTimeInterval: 1 / 30, repeats: true) { [weak self] x in guard let self else { return x.invalidate() }; let k = min(1, (CACurrentMediaTime() - t0) / sek)
            if tashat { x.invalidate(); idet = false; return scenka() }; okno.setFrameOrigin(NSPoint(x: n.x + dx * k, y: n.y + dy * k)); kanalRyadom(); if k >= 1 { x.invalidate(); idet = false; scenka(); razmesti() } }
    }
    func zapomni() { pishi("nastrojki.json", ["vid": 2, "rost": rost, "bukvy": Mera.bukvy, "vidno": neprozr, "spokojno": spokojno, "slova": slovaVidno, "znaet": znaet, "klod": mikser.klod, "ostalnoe": mikser.ostalnoe, "golos": mikser.golos.rawValue]) }
    func prozrachnost(_ v: Double) { neprozr = min(max(v, 0.2), 1); CATransaction.begin(); CATransaction.setDisableActions(true); f.klod.opacity = Float(neprozr); f.scena.sloj.opacity = Float(neprozr); CATransaction.commit(); zapomni() }
    func razmer(_ v: Double) { rost = min(max(v, Klodik.PREDEL.lowerBound), Klodik.PREDEL.upperBound); stoit = true; razmesti(); stoit = false; zapomni() }
    func tiho() { f.tiho = spokojno || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion; f.lico(f.vid); f.igraj(nil); scenka() }

    // MARK: лицо
    /// Говорит — важнее всего, рот должен быть виден; дальше дело чата; идёт разговор — слушает; тихо 10 минут — спит.
    func lico() {
        let t = CACurrentMediaTime(), svezho = t - ot5Kogda < 45, x: Vid, v = v
        if rech.idet || golosa.chitaet || t < kanal.govoritDo { x = .govorit } else if s.razgovor, vzglyad?.stadiya == .dumaet { x = .dumaet }
        else if svezho, let w = Vid(rawValue: ot5), w != .pokoj, !(v.razgovor && w == .slushaet) { x = w }
        else if v.razgovor { x = v.mik == .vkl ? .slushaet : .pokoj }
        else { x = t - ot5Smena > 600 ? .spit : .pokoj }
        if x != f.vid { f.lico(x); if x == .govorit { rotIdet() } }
        if kanal.otvetId != otvetBylId { if !otvetBylId.isEmpty { gotovoDo = t + 4; DispatchQueue.main.asyncAfter(deadline: .now() + 4.1) { [weak self] in self?.lico() } }; otvetBylId = kanal.otvetId }
        var lovlyu = nadBroskom; switch kanal.fajl { case .stavlyu, .vstal: lovlyu = true; default: break }
        let n: Nastroj = lovlyu ? .pojmal : t < gotovoDo && x != .govorit ? .gotovo : [.govorit: .govorit, .slushaet: .slushaet, .dumaet: .dumaet, .chitaet: .rabotaet, .pishet: .rabotaet, .spit: .spit][x] ?? .pokoj
        if n != nastroj { let byl = nastroj; nastroj = n; kv.nastroj(n); smenilos(byl) }; scenka(); let kr = kanal.est && (kanal.z.idet || n == .rabotaet); if kr != krupno, !tashat { krupno = kr; razmesti() }
    }

    // MARK: сценки
    /// Чем занят: пишет, читает, думает — так говорит журнал; какую из подходящих сценок показать, меняем раз в 15–24 секунды, а между ними он 10 секунд просто сидит.
    static let KRUG: [String: [Scenka]] = ["pishet": [.nout, .pishet, .chinit, .nout, .proverjaet], "chitaet": [.chitaet, .ischet], "dumaet": [.reshaet]]
    func smenilos(_ byl: Nastroj) {
        let t = CACurrentMediaTime(); if nastroj == .rabotaet || nastroj == .dumaet { if rabotaS == 0 { rabotaS = t } }
        if nastroj == .gotovo, !kanal.z.idet { razovaya = rabotaS > 0 && t - rabotaS > 60 ? .prazdnik : .gotovo }   // большой праздник — только после долгой работы
        if nastroj != .rabotaet, nastroj != .dumaet { rabotaS = 0 }
    }
    func scenka() {
        let t = CACurrentMediaTime(); var s: Scenka?
        if tashat || pult.otkryt && nastroj != .rabotaet { s = nil } else if idet { s = .idet } else if nadBroskom { s = .lovit } else if nastroj == .pojmal { s = .pojmal } else if kanal.z.idet { s = nil }   // на звонке спокойный
        else if kanal.zvonyu { s = .zvonit } else if let r = razovaya { s = r }
        else if nastroj == .rabotaet || nastroj == .dumaet, let l = Klodik.KRUG[ot5] {
            if ot5 != krugChego { krugChego = ot5; krugNomer = 0; krugDo = t + 18; pauza = false } else if t > krugDo { pauza.toggle(); if !pauza { krugNomer += 1 }; krugDo = t + (pauza ? 10 : [18, 15, 24][krugNomer % 3]) }
            s = f.tiho || !pauza ? l[krugNomer % l.count] : nil
            if let x = s, x.sprava > 0, let e = ekranKlodika(), naEkrane.maxX + x.sprava * 5 * m > e.visibleFrame.maxX { s = .nout }   // справа нет места под предмет — печатает лицом
            krugBudil?.invalidate(); if !f.tiho { krugBudil = Timer.scheduledTimer(withTimeInterval: max(0.1, krugDo - t + 0.05), repeats: false) { [weak self] _ in self?.scenka() }; krugBudil?.tolerance = 0.5 }
        } else if nastroj == .spit { s = .spit }
        if let p = probaScenka { s = p }
        if s != f.scena.ta { f.igraj(s); if f.vid == .govorit, s == nil { rotIdet() }; kanalRyadom() }
    }

    // MARK: канал с чатом
    /// Что видно людям: звонок Claude — по его команде, он виден и через мост; разговор самого Duet — по-прежнему по Duet.
    var duetskij: Bool { s.razgovor && !s.slyshitClaude }
    var v: Sostoyanie {
        guard kanal.est, !duetskij else { return s }; var x = s; let z = kanal.z
        x.znaem = kanal.znaem; x.razgovor = z.idet; x.slyshitClaude = false; x.mikDuet = z.idet && !kanal.poteryan ? z.mik : nil; x.mikMaka = z.mak.isEmpty && !kanal.poteryan ? s.mikMaka : nil; x.golos = z.idet && z.golosEst ? z.golos : nil; return x
    }
    func svyazhiKanal() {
        kanal.stalo = { [weak self] in guard let self else { return }; if !pult.otkryt { kv.risuj() }; kanalRyadom(); doroga.sverit(); slovaRyadom(); f.mikrofon(znachokNaZverke, m); lico(); pult.s = v; if pult.otkryt { pult.risuj() }; if kanal.govoritDo > CACurrentMediaTime() { DispatchQueue.main.asyncAfter(deadline: .now() + kanal.govoritDo - CACurrentMediaTime() + 0.05) { [weak self] in self?.lico() } } }
        kanal.nachalsya = { [weak self] in guard let self else { return }; ot5Smena = CACurrentMediaTime(); if golosa.zvuchit { golosa.stoj() }; if pult.otkryt { pultZakryt() } }   // начался звонок — двух голосов и двух окон сразу не будет
        pult.kanal = kanal.est ? kanal : nil; pult.svoj = { [weak self] in guard let self else { return false }; return kanal.est && !duetskij }
        kv.slovaVidno = slovaVidno; kv.nastrojki = { [weak self] in self?.pultVklVykl() }; kv.escNuzhen = { [weak self] da in guard let self, !pult.otkryt else { return }; escVkl(da) }
        guard kanal.est else { return }; ruka.registerForDraggedTypes(Brosok.vidy); kanalRyadom(); kanal.start(); doroga.start()
    }
    /// Esc: настройки → чат → отмена звонка. Идущий звонок не кладёт, файл не теряет.
    func escNazhat() { if pult.otkryt { pultZakryt() } else if kv.otkryt { kv.otkryt = false } else if kanal.zvonyu { kanal.polozhit() } }
    func kanalRyadom() { guard kanal.est, let e = ekranKlodika() else { return }; kv.sprava = (f.scena.ta?.sprava ?? 0) * 5 * m; kv.vstan(u: naEkrane, na: e.visibleFrame) }
    /// Щелчок: звонка нет — позвонить, звоню — отменить, идёт — выключить или включить микрофон. Команды звонка нет или говорит Duet — пульт, как раньше.
    func shchelchok() {
        guard kanal.zvonki, !duetskij, !pult.otkryt else { return pultVklVykl() }; podskazka.uberi()
        if kanal.z.idet { if !kanal.tolkoChto { kanal.mikrofon() } } else if kanal.zvonyu { kanal.polozhit() } else { kanal.pozvonit() }
    }
    func pojmal(_ b: NSPasteboard) { Brosok.vzyat(b) { [weak self] f, beda in guard let self else { return }; if let beda { kanal.skazhi(beda) }; kanal.bros(f); lico() } }

    // MARK: речь
    /// Идёт разговор — окно Duet читаем трижды в секунду, нет разговора — не читаем совсем.
    func slushajRech() {
        guard s.razgovor, s.dostup else { chasy?.invalidate(); chasy = nil; vzglyad = nil; rotTaimer?.invalidate(); rotTaimer = nil; rech.konec(); return }
        guard chasy == nil else { return }; chasy = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in self?.posmotri() }; chasy?.tolerance = 0.03
    }
    func posmotri() {
        guard !chitayu else { return }; chitayu = true
        Duet.ochered.async { let v = Chtec.vzglyad(); DispatchQueue.main.async { [self] in chitayu = false; guard var v, chasy != nil else { return }; poZvuku(&v); dnevnik(v); vzglyad = v; rech.uvidel(v); lico() } }
    }
    /// Есть разрешение на звук — говорит ли, решает сила голоса, и рот идёт за ней; нет — по надписи Duet.
    func poZvuku(_ v: inout Vzglyad) {
        guard let g = mikser.sila else { rotTaimer?.invalidate(); rotTaimer = nil; return }; let t = CACurrentMediaTime(); if g > 0.03 { slyshno = t }
        if t - slyshno < 0.6 { v.stadiya = .govorit } else if v.stadiya == .govorit || v.stadiya == nil { v.stadiya = .slushaet }
        if rotTaimer == nil { rotTaimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in guard let self, let g = mikser.sila else { return }; if g > 0.03 { slyshno = CACurrentMediaTime() }; f.rotNa(g) } }
    }
    func rotIdet() { guard rotTaimer == nil else { return }; f.govori(rech.list?.rot ?? [], rech.list?.dlina ?? 1, proshlo: rech.list == nil ? 0 : rech.proshlo) }
    func slovaRyadom() { guard slovaVidno, !rech.tekst.isEmpty, !kanal.z.idet, let e = ekranKlodika() else { return oblachko.okno.orderOut(nil) }; oblachko.pokazhi(rech.tekst, u: naEkrane, na: e.visibleFrame) }
    /// Для проверки: когда какая надпись и сколько букв; самих слов нет.
    func dnevnik(_ v: Vzglyad) {
        let x = "\(v.stadiya?.rawValue ?? "нет") букв \(v.tekst.count) свежая \(v.svezh ? 1 : 0) узлов \(v.uzlov) выход \(Zvuk.vyvodit() ? 1 : 0)"; guard x != zapisano else { return }; zapisano = x
        let p = papka + "/rech.log"; if ((try? FileManager.default.attributesOfItem(atPath: p))?[.size] as? Int ?? 0) > 300_000 { try? FileManager.default.removeItem(atPath: p) }
        if !FileManager.default.fileExists(atPath: p) { FileManager.default.createFile(atPath: p, contents: nil, attributes: [.posixPermissions: 0o600]) }
        if let h = FileHandle(forWritingAtPath: p) { h.seekToEndOfFile(); h.write(Data("\(String(format: "%.2f", Date().timeIntervalSince1970)) \(x)\n".utf8)); try? h.close() }
    }
    func prishlo(_ x: String) {
        let t = CACurrentMediaTime(); guard Vid(rawValue: x) != nil else { return }; ot5Kogda = t
        if x != ot5 { ot5 = x; ot5Smena = t; lico() }
    }

    // MARK: настоящее состояние
    /// Пульт открыт — раз в 0,7 с, идёт разговор — раз в 1,5 с, иначе раз в 3 с.
    func tik() {
        takt?.invalidate(); if proveryayu, CACurrentMediaTime() - sprosil > 5 { var n = s; n.znaem = false; n.mikDuet = nil; n.golos = nil; novoe(n) }; proverit(); takt = Timer.scheduledTimer(withTimeInterval: pult.otkryt ? 0.7 : s.razgovor ? 1.5 : 3, repeats: false) { [weak self] _ in self?.tik() }; takt?.tolerance = 0.3
    }
    private var proveryayu = false
    func proverit() {
        guard !proveryayu, !zanyat else { return }; proveryayu = true; sprosil = CACurrentMediaTime()
        Duet.ochered.async { let n = Sostoyanie.seychas(); DispatchQueue.main.async { [self] in proveryayu = false; if !zanyat { novoe(n) } } }
    }
    /// Duet на миг не ответил — верим прошлому пять секунд, дольше — честный вопрос вместо старой уверенности.
    func novoe(_ x: Sostoyanie) {
        let t = CACurrentMediaTime(); if x.yasno { yasnoKogda = t }; let n = x.yasno || t - yasnoKogda > 5 ? x : s; if n.razgovor != s.razgovor { ot5Smena = t }
        if n.razgovor, golosa.zvuchit { golosa.stoj() }   // начался звонок — двух голосов сразу не будет
        if n != s { s = n; f.mikrofon(znachokNaZverke, m) }; slushajRech(); mikser.takt(razgovor: s.razgovor); if !mikser.beda.isEmpty, bedaDo == 0, pult.otkryt { skazhi(mikser.beda) }; nakleyMikser()
        lico(); if bedaDo > 0, t > bedaDo { bedaDo = 0; pult.beda = "" }
        pult.s = v; if pult.otkryt { pult.risuj() }
    }
    /// Пульт уже закрыт — слова у самого Клодика, иначе их никто не увидит.
    func skazhi(_ x: String) {
        guard !pult.otkryt else { pult.beda = x; bedaDo = CACurrentMediaTime() + 12; return pult.risuj() }; guard let e = ekranKlodika() else { return }
        podskazka.pokazhi(x, u: naEkrane, na: e.visibleFrame); slovDo = CACurrentMediaTime() + 6; DispatchQueue.main.asyncAfter(deadline: .now() + 6.1) { [self] in if CACurrentMediaTime() > slovDo { podskazka.uberi() } }
    }

    // MARK: пульт
    func svyazhiPult() {
        pult.prozr.stav((1 - neprozr) / 0.8); pult.razmer.stav(dolyaRosta); pult.bukvy.stav((Mera.bukvy - 18) / 16); pult.bukvyDelo = { [weak self] in Mera.bukvy = (18 + $0 * 16).rounded(); self?.zapomni() }; pult.slovaVidno = slovaVidno; nakleyMikser()
        pult.mikser = { [weak self] k, o in guard let self else { return }; if let k { mikser.klod = k }; if let o { mikser.ostalnoe = o }; nakleyMikser(); mikser.takt(razgovor: s.razgovor); zapomni() }
        pult.okrasit = { [weak self] in guard let self else { return }; mikser.golos = Usilenie.Golos(rawValue: (mikser.golos.rawValue + 1) % Usilenie.Golos.allCases.count)!; nakleyMikser(); mikser.takt(razgovor: s.razgovor); zapomni(); pult.risuj() }
        pult.slovaVkl = { [weak self] in guard let self else { return }; slovaVidno.toggle(); pult.slovaVidno = slovaVidno; kv.slovaVidno = slovaVidno; slovaRyadom(); zapomni(); pult.risuj() }
        pult.prozrachnost = { [weak self] in self?.prozrachnost($0) }; pult.rost = { [weak self] in self?.razmer(Klodik.PREDEL.lowerBound + $0 * (Klodik.PREDEL.upperBound - Klodik.PREDEL.lowerBound)) }; pult.zakryt = { [weak self] in self?.pultZakryt() }; pult.postav = { [weak self] in self?.pultRyadom() }
        pult.tiho = spokojno; pult.bezDvizheniya = { [weak self] in guard let self else { return }; spokojno.toggle(); pult.tiho = spokojno; tiho(); zapomni(); pult.risuj() }
        pult.golosa = golosa; golosa.beda = { [weak self] in self?.skazhi($0) }; golosa.stalo = { [weak self] in self?.lico(); self?.pult.risuj() }; golosa.uberiPult = { [weak self] in self?.pultZakryt() }; golosa.verniPult = { [weak self] in guard let self, !pult.otkryt else { return }; pult.otkroj = .golos; pultVklVykl() }
        pult.chitat = { [weak self] in guard let self else { return }; if golosa.chitaet { return golosa.stoj() }; if !PROBA, kanal.est, !duetskij { return golosa.chitaj(kanal.otvet) }; Duet.ochered.async { let t = PROBA && !self.probaTekst.isEmpty ? self.probaTekst : Chtec.vzglyad()?.tekst ?? ""; DispatchQueue.main.async { self.golosa.chitaj(t) } } }
        pult.vUgol = { [weak self] in guard let self, let e = ekranKlodika() else { return }; pishi("mesto.json", ["ekran": klyuch(e), "x": 0.006, "y": 0.004]); doroga.zabud(); razmesti() }   // угол этого же монитора
        pult.sistemnoTiho = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }; pult.delai = { [weak self] in self?.delai($0, $1) }
    }
    func nakleyMikser() { pult.mikserEst = mikser.mozhno; pult.gromkostKlod = mikser.klod; pult.gromkostOst = mikser.ostalnoe; pult.okras = mikser.golos.imya }
    func delai(_ slova: String, _ d: @escaping () -> String?) {
        guard !zanyat else { return }; zanyat = true; pult.zanyato = slova; pult.beda = ""; bedaDo = 0; pult.risuj()
        Duet.ochered.async { let b = d(), n = Sostoyanie.seychas(); DispatchQueue.main.async { [self] in zanyat = false; pult.zanyato = ""; if let b { skazhi(b) }; novoe(n) } }
    }
    func pultRyadom() { guard pult.otkryt, !stoit, let e = ekranKlodika() else { return }; pult.vstan(u: naEkrane, na: e.visibleFrame) }
    func ekranKlodika() -> NSScreen? { let t = naEkrane; return NSScreen.screens.first { $0.frame.contains(CGPoint(x: t.midX, y: t.midY)) } ?? ekran() }
    func pultVklVykl() {
        if pult.otkryt { return pultZakryt() }; podskazka.uberi(); pult.s = v; pult.risuj(); guard let e = ekranKlodika() else { return }
        pult.vstan(u: naEkrane, na: e.visibleFrame); pult.okno.orderFrontRegardless(); escVkl(true); kv.skryt = true; tik(); golosa.sprosi(); if znaet < 5 { znaet += 1; zapomni() }
        if !NEVIDIMO { mimo = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.pultZakryt() } }   // щёлкнул в другом окне — пульт ушёл и Esc снова их
    }
    func pultZakryt() { if let m = mimo { NSEvent.removeMonitor(m); mimo = nil }; pult.okno.orderOut(nil); escVkl(false); pult.beda = ""; bedaDo = 0; pult.otkroj = .nichego; if kanal.est { kv.skryt = false } }
    /// Esc закрывает пульт, пока он открыт, и не доходит до разговора в Duet, где он завершил бы звонок.
    func escLovit() {
        var t = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in DispatchQueue.main.async { klodik.escNazhat() }; return noErr }, 1, &t, nil, nil)
    }
    func escVkl(_ da: Bool) {
        if let e = esc { UnregisterEventHotKey(e); esc = nil }
        if da, !NEVIDIMO { RegisterEventHotKey(UInt32(kVK_Escape), 0, EventHotKeyID(signature: 0x4B4C4F44, id: 1), GetApplicationEventTarget(), 0, &esc) }
    }
    func navel(_ da: Bool) {
        doroga.sverit(); guard CACurrentMediaTime() > slovDo else { return }; navedeno = da; guard da else { return podskazka.uberi() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [self] in
            guard navedeno, !tashat, !pult.otkryt, !ruka.nazhata, let e = ekranKlodika() else { return }
            // Чему научился, о том не напоминаем: после пяти открытий пульта — только про микрофон
            if kanal.zvonki, !duetskij { return }; let x = [v.znachok == .vykl ? "Микрофон выключен" : v.mik == .neyasno ? "Микрофон не вижу" : "", znaet < 5 ? "Щёлкни — пульт, зажми и тащи — переставить" : ""].filter { !$0.isEmpty }; guard !x.isEmpty else { return }
            podskazka.pokazhi(x.joined(separator: "\n"), u: naEkrane, na: e.visibleFrame); DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [self] in if CACurrentMediaTime() > slovDo { podskazka.uberi() } }   // мышь осталась лежать на нём — подсказка не висит
        }
    }

    // MARK: связь
    func status() -> String {
        let t = naEkrane, o: [String: Any] = ["vid": f.vid.rawValue, "scenka": f.scena.ta?.rawValue ?? "", "ot5": ot5, "ekran": ekranKlodika()?.localizedName ?? "", "telo": [t.minX, t.minY, t.width, t.height].map { ($0 * 10).rounded() / 10 }, "vidno": okno.isVisible, "ekranov": NSScreen.screens.count, "pid": getpid(), "pult": pult.otkryt, "rost": rost, "neprozr": neprozr, "tiho": f.tiho,
            "razgovor": s.razgovor, "mikMaka": s.mikMaka as Any? ?? NSNull(), "mikDuet": s.mikDuet as Any? ?? NSNull(), "golos": s.golos as Any? ?? NSNull(), "dostup": s.dostup, "duet": s.duetOtkryt, "znaem": s.znaem, "okno": s.okno, "mik": "\(s.mik)", "znachok": !f.znachok.isHidden, "rech": rech.osnovanie, "stadiya": vzglyad?.stadiya?.rawValue ?? "", "mikser": Razreshenie.est(), "gromkost": Gromkost.skolko() as Any? ?? NSNull(), "slova": oblachko.okno.isVisible, "beda": pult.beda, "nastroj": nastroj.rawValue, "kanal": kanal.svodka, "otstup": kanal.est ? Double(doroga.otstup) : 0, "lovit": kanal.est ? kv.lovit : ""]
        return (try? JSONSerialization.data(withJSONObject: o, options: .sortedKeys)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
    /// Строка — слово-лицо; «?» — что сейчас.
    func stroka(_ x: String) -> String? {
        for q in ["chat", "otvet"] where x.hasPrefix(q + " {") { kanal.izZhurnala(q, String(x.dropFirst(q.count + 1))); return nil }   // от zhurnal.py: чат и его последний ответ, только в память
        switch x {
        case "?": return status()
        case "mikser_sprosi": if Razreshenie.est() != 0 { Razreshenie.sprosi { _ in } }; return "\(Razreshenie.est())"   // окно macOS «Разрешить запись системного звука»; решает человек, зовёт ustanovit.sh mikser
        case "zamri", "otomri": f.tiho = x == "zamri"; f.lico(f.vid); return "ок"   // замер нагрузки: без движения и с ним, в настройках не остаётся
        case "mik_vkl": Duet.ochered.async { _ = Zvuk.vyklyuchi(false) }; return nil   // перед выключением службы: не оставить микрофон молчащим
        default: if PROBA, let o = proba(x) { return o }; prishlo(x); return nil
        }
    }
    func svyaz(_ put: String) {
        var a = sockaddr_un(); a.sun_family = sa_family_t(AF_UNIX); signal(SIGPIPE, SIG_IGN); umask(0o077); unlink(put)
        guard put.utf8.count < 104 else { fputs("путь длинный\n", stderr); return }
        withUnsafeMutableBytes(of: &a.sun_path) { b in _ = put.withCString { strlcpy(b.baseAddress!.assumingMemoryBound(to: CChar.self), $0, b.count) } }
        let s = socket(AF_UNIX, SOCK_STREAM, 0), l = socklen_t(MemoryLayout<sockaddr_un>.size)
        guard withUnsafePointer(to: &a, { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(s, $0, l) } }) == 0, listen(s, 4) == 0 else { fputs("связь: \(String(cString: strerror(errno)))\n", stderr); return }
        Thread.detachNewThread { [self] in
            while true {
                let k = accept(s, nil, nil); if k < 0 { usleep(200_000); continue }
                Thread.detachNewThread { [self] in
                    var tv = timeval(tv_sec: 40, tv_usec: 0); setsockopt(k, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
                    var b = [UInt8](repeating: 0, count: 4096), hvost = Data()
                    while case let q = read(k, &b, b.count), q > 0 {
                        hvost.append(contentsOf: b[0..<q]); guard let n = hvost.lastIndex(of: 10) else { if hvost.count > 32768 { break }; continue }; let ch = String(decoding: hvost[..<n], as: UTF8.self).components(separatedBy: "\n"); hvost = Data(hvost[(n + 1)...])
                        for x in ch { if let o = DispatchQueue.main.sync(execute: { self.stroka(x) }) { _ = (o + "\n").withCString { write(k, $0, strlen($0)) } } }
                    }
                    close(k)
                }
            }
        }
    }
}

let zamok = open(papka + "/zamok", O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
var zhdem = 0; while flock(zamok, LOCK_EX | LOCK_NB) != 0 { zhdem += 1; if zhdem > 20 { exit(0) }; usleep(200_000) }   // прежняя ещё уходит — ждём до 4 секунд; вторая копия не нужна
let app = NSApplication.shared; app.setActivationPolicy(.accessory)
let klodik = Klodik(); app.delegate = klodik; app.run()
