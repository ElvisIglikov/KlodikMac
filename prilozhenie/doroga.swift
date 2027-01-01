// Клодик уступает дорогу. Он всегда поверх окон, поэтому без звонка отходит вбок, когда курсор остановился на том, что под ним, и возвращается, когда место свободно.
// Щелчки ловят только он сам и кнопки: остальное облачко для мыши прозрачно (KanalVid.skvoz). Клавиши и экран не читает — только где курсор.
import AppKit

final class Doroga {
    static let NA_SLOVAH = 0.35, NA_NEM = 6.0, SVOBODNO = 2.0, OTHOD: CGFloat = 70   // сколько курсор стоит на словах, на самом Клодике или кнопке; сколько ждать, чтобы вернуться; просвет до курсора
    private unowned let k: Klodik; init(_ k: Klodik) { self.k = k }
    private(set) var otstup: CGFloat = 0       // насколько сейчас отошёл от своего места; в mesto.json не пишется
    var kursor = NEVIDIMO ? NSPoint(x: -1e5, y: -1e5) : nil   // проба: курсор подставной, настоящего не видит
    private var sledit: Any?, budil: Timer?, naSlovah = 0.0, naNem = 0.0, pusto = 0.0

    func start() { if !NEVIDIMO { sledit = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in self?.sverit() } }; sverit() }
    /// Место выбрали заново — рукой, кнопкой или сменой монитора.
    func zabud() { otstup = 0; naSlovah = 0; naNem = 0; pusto = 0 }

    private func ramki(_ dx: CGFloat) -> [NSRect] { guard let d = k.doma() else { return [] }; let u = k.telo.offsetBy(dx: d.x + dx, dy: d.y); return [u] + k.kv.ramki(u: u) }
    private func ryadom(_ r: [NSRect], _ p: NSPoint, _ z: CGFloat) -> Bool { r.contains { $0.insetBy(dx: -z, dy: -z).contains(p) } }
    /// Есть ли у Клодика дело, от которого он не отходит: звонок, файл, открытый чат, пульт, его тащат или к нему что-то несут.
    private var svoboden: Bool { !k.tashat && !k.idet && !k.pult.otkryt && !k.kv.otkryt && !k.nadBroskom && !(kursor == nil && NSEvent.pressedMouseButtons != 0) }
    private var mozhnoOtojti: Bool { svoboden && !k.kanal.z.idet && k.kanal.delo.isEmpty && k.kanal.fajl == .net }

    func sverit() {
        guard k.kanal.est else { return }; let p = kursor ?? NSEvent.mouseLocation, t = CACurrentMediaTime(); k.f.vzor.sledi(p, k.naEkrane); k.kv.skvoz(p); budil?.invalidate(); budil = nil
        let tut = ramki(otstup), blizko = ryadom(tut, p, 40)
        if k.idet { return zavedi(0.1) }
        let naKnopke = tut.first.map { $0.insetBy(dx: -16, dy: -16).contains(p) } == true || k.kv.nadKnopkoj(p, 14), vnutri = ryadom(tut, p, 0)
        if vnutri, !naKnopke { if naSlovah == 0 { naSlovah = t } } else { naSlovah = 0 }
        if vnutri, naKnopke { if naNem == 0 { naNem = t } } else { naNem = 0 }
        if mozhnoOtojti, naSlovah > 0 && t - naSlovah >= Doroga.NA_SLOVAH || naNem > 0 && t - naNem >= Doroga.NA_NEM { naSlovah = 0; naNem = 0; if let dx = kuda(p) { return idti(dx) } }
        if otstup != 0 {   // домой — когда курсор ушёл и от его места, и от него самого
            if blizko || !svoboden || ryadom(ramki(0), p, 60) { pusto = 0 } else if pusto == 0 { pusto = t } else if t - pusto >= Doroga.SVOBODNO { pusto = 0; return idti(0) }
        }
        if blizko { zavedi(0.08) } else if otstup != 0 { zavedi(0.4) }
    }
    private func zavedi(_ s: Double) { budil = Timer.scheduledTimer(withTimeInterval: s, repeats: false) { [weak self] _ in self?.sverit() }; budil?.tolerance = s / 4 }
    /// Ближайшее место на той же высоте, откуда ни он, ни облачко, ни кнопки курсор не закрывают. Своё место — первым.
    private func kuda(_ p: NSPoint) -> CGFloat? {
        guard let e = k.ekran()?.frame, let d = k.doma() else { return nil }; let u = k.telo.offsetBy(dx: d.x, dy: d.y)
        func svobodno(_ dx: CGFloat) -> Bool { u.minX + dx >= e.minX + 4 && u.maxX + dx <= e.maxX - 4 && !ryadom(ramki(dx), p, Doroga.OTHOD) }
        if otstup != 0, svobodno(0) { return 0 }
        for i in 1..<Int(e.width / 20) { for z in [-1.0, 1.0] { let dx = otstup + z * CGFloat(i) * 20; if svobodno(dx) { return dx } } }; return nil
    }
    private func idti(_ dx: CGFloat) { otstup = dx; guard let d = k.doma() else { return }; k.dojti(d.x + dx - k.okno.frame.minX, d.y - k.okno.frame.minY, skorost: 700, predel: 0.7); zavedi(0.1) }
}
