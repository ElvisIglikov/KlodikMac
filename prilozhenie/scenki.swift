// Сценки Клодика: что он делает на самом деле — тем и занят. Всё рисует код, чужих картинок и кадров нет.
// Клетка — 1/16 роста; тело x 7–23, y 7–23, y вниз. 12 кадров в секунду и только пока сценка идёт; кадр не изменился — не рисуем.
import AppKit

enum Scenka: String, CaseIterable { case nout, pishet, tyanetsya, reshaet, chitaet, ischet, chinit, proverjaet, lovit, pojmal, gotovo, prazdnik, spit, zvonit, idet
    var rabota: Bool { [.nout, .pishet, .reshaet, .chitaet, .ischet, .chinit, .proverjaet].contains(self) }
    /// Сколько клеток нужно справа от тела: туда кнопку не ставим.
    var sprava: CGFloat { self == .proverjaet ? 10 : self == .chinit ? 9 : 0 }
    /// Разовая: сколько идёт. nil — по кругу.
    var dlina: Double? { switch self { case .gotovo: 900; case .prazdnik: 1900; default: nil } }
    var poza: Double { switch self { case .nout, .pishet, .idet: 0; case .tyanetsya: 700; case .pojmal: 900; case .proverjaet: 2700; case .prazdnik: 1300; case .reshaet: 900; default: 600 } }
}

final class Holst {
    static let POLE = CGRect(x: -5, y: -6, width: 60, height: 30)   // клетки
    private let g: CGContext; let k: CGFloat
    init?(_ k: CGFloat) { self.k = k; guard let c = CGContext(data: nil, width: Int(Holst.POLE.width * k), height: Int(Holst.POLE.height * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        g = c; g.setShouldAntialias(false); g.translateBy(x: 0, y: CGFloat(g.height)); g.scaleBy(x: k, y: -k); g.translateBy(x: -Holst.POLE.minX, y: -Holst.POLE.minY) }
    var kartinka: CGImage? { g.makeImage() }
    static func c(_ h: Int, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }
    func r(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Int, _ a: CGFloat = 1) { guard w > 0, h > 0 else { return }; let q = { (v: Double) in (v * 4).rounded() / 4 }; g.setFillColor(Holst.c(c, a)); g.fill(CGRect(x: q(x), y: q(y), width: q(w), height: q(h))) }
    func povernut(_ gr: Double, _ x: Double, _ y: Double, _ d: () -> Void) { g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: gr * .pi / 180); g.translateBy(x: -x, y: -y); d(); g.restoreGState() }
    func sdvinut(_ x: Double, _ y: Double, _ d: () -> Void) { g.saveGState(); g.translateBy(x: x, y: y); d(); g.restoreGState() }
    func lupa(_ x: Double, _ y: Double, _ r: Double) { g.setShouldAntialias(true); let k = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r); g.setFillColor(Holst.c(0xC8E6F0, 0.28)); g.fillEllipse(in: k); g.setStrokeColor(Holst.c(0x91BDCF)); g.setLineWidth(1); g.strokeEllipse(in: k); g.setShouldAntialias(false) }
    var vzor = CGPoint.zero
    func glaz(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { r(x + vzor.x, y + vzor.y, w, h, Scena.CH) }
}

/// Поза спереди: y — присел(+), hop — прыжок, la и ra — сдвиг лап, prischur — глаза щёлочками, son — закрыты.
struct Poza { var x = 0.0, y = 0.0, hop = 0.0, rot = 0.0, ex = 0.0, ey = 0.0, eh = 2.4, bl = 0.0, la = (0.0, 0.0), ra = (0.0, 0.0), lw = 4.0, lh = 4.0, ug = 0.0, prischur = false, son = false, krupnyjGlaz = false, pered: ((Holst) -> Void)? }

final class Scena {
    static let RY = 0xDA7758, TM = 0xBE684D, CH = 0x0A0A0A, BI = 0x7DE3C7, ZO = 0xE8C96A
    let sloj = CALayer()
    private(set) var ta: Scenka?, risunok: Scenka?
    private var bylTihij = false, t0 = 0.0, taimer: Timer?, k: CGFloat = 5.5
    var tiho = false, nalevo = false, konchilas: (() -> Void)?, prosnulsya: (() -> Void)?
    var vzor = CGPoint.zero { didSet { if vzor != oldValue && !tiho { risuj() } } }
    init() { sloj.isHidden = true; sloj.anchorPoint = .zero; sloj.bounds = CGRect(x: 0, y: 0, width: Holst.POLE.width * 5, height: Holst.POLE.height * 5); sloj.position = CGPoint(x: 0, y: 5); sloj.magnificationFilter = .nearest; sloj.minificationFilter = .linear }
    /// 5 единиц рисунка Figura — одна клетка; m — точек в единице.
    func masshtab(_ m: CGFloat) { let n = max(2, (5 * m * 2 * 4).rounded() / 4); if n != k { k = n; risuj() } }
    /// Внешняя сценка видна в ta. Своя — набор текста и потягивание после сна — уступает ей сразу же.
    func idi(_ s: Scenka?, vid: Vid) {
        let prosypaetsya = !tiho && vid == .pokoj && (ta == .spit || risunok == .tyanetsya)
        let nov: Scenka? = s ?? (vid == .pishet ? .pishet : prosypaetsya ? .tyanetsya : nil)
        ta = s
        guard nov != risunok || tiho != bylTihij else { return }; bylTihij = tiho
        risunok = nov; t0 = CACurrentMediaTime(); taimer?.invalidate(); taimer = nil
        CATransaction.begin(); CATransaction.setDisableActions(true); sloj.isHidden = nov == nil; CATransaction.commit()
        guard let nov else { return }; risuj()
        if tiho {
            let t = t0
            if let d = nov.dlina { DispatchQueue.main.asyncAfter(deadline: .now() + d / 1000) { [weak self] in if self?.t0 == t { self?.konchilas?() } } }
        } else { zavedi(nov == .spit ? 0.5 : 1/12) }
    }
    private func zavedi(_ sek: Double) {
        taimer?.invalidate()
        taimer = Timer.scheduledTimer(withTimeInterval: sek, repeats: true) { [weak self] _ in self?.risuj() }
        taimer?.tolerance = 0.01
    }
    private func risuj() {
        guard let s = risunok else { return }; let t = tiho ? s.poza : (CACurrentMediaTime() - t0) * 1000
        if !tiho, let d = s.dlina, t >= d { konchilas?(); return }
        if ta == nil && s == .tyanetsya && t >= 1900 {
            risunok = nil; taimer?.invalidate(); taimer = nil; sloj.isHidden = true; prosnulsya?(); return
        }
        guard let h = Holst(k) else { return }
        if !tiho && s != .spit { h.vzor = vzor }
        Scena.kadr(s, t, h); guard let i = h.kartinka else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); sloj.contents = i; CATransaction.commit()
    }
    static func snimok(_ s: Scenka, _ t: Double, _ k: CGFloat) -> CGImage? { let h = Holst(k); if let h { kadr(s, t, h) }; return h?.kartinka }

    // MARK: опоры
    static func K(_ t: Double, _ a: (Double, Double)...) -> Double { if t <= a[0].0 { return a[0].1 }; for i in 1..<a.count where t < a[i].0 { let k = (t - a[i-1].0) / (a[i].0 - a[i-1].0); return a[i-1].1 + (a[i].1 - a[i-1].1) * (k < 0.5 ? 2 * k * k : 1 - 2 * (1 - k) * (1 - k)) }; return a.last!.1 }
    static func H(_ t: Double, _ a: (Double, Double)...) -> Double { a.last { t >= $0.0 }?.1 ?? a[0].1 }
    static func F(_ h: Holst, _ p: Poza) {
        h.sdvinut((p.x * 4).rounded() / 4, (-p.hop * 4).rounded() / 4) { h.povernut(p.rot, 15, 23) {
            func lapa(_ o: (Double, Double), _ b: Bool, _ sverhu: Bool) { let L = (b ? 23 : 3) + o.0, vn = b ? L < 22 : L > 4.5, Y = 11 + p.y + o.1; guard vn == sverhu else { return }; if p.ug != 0 { h.povernut(b ? p.ug : -p.ug, b ? 23 : 7, Y + 2) { h.r(L, Y, 4, 4, RY) } } else { h.r(L, Y, p.lw, p.lh, vn ? TM : RY) } }
            lapa(p.la, false, false); lapa(p.ra, true, false); for x in [7.0, 11, 17, 21] { h.r(x, 18 + p.y, 2, 5 - p.y, RY) }; h.r(7, 7 + p.y, 16, 12, RY)
            for x in [9.0, 19] { let y = 9.2 + p.y + p.ey, v = max(0.5, p.eh * (1 - p.bl))
                if p.son { h.r(x - 0.25, y + 1.5, 2.5, 0.75, CH) } else if p.prischur { h.povernut(x < 15 ? -8 : 8, x + 1, y + 0.6) { h.r(x + p.ex - 0.25 + h.vzor.x, y + h.vzor.y, 2.5, 1.2, CH) } } else if p.krupnyjGlaz, x == 9 { h.r(x - 0.8, y - 0.8, 3.6, 4, CH) } else { h.glaz(x + p.ex, y + (2.4 - v) / 2, 2, v) } }
            lapa(p.la, false, true); lapa(p.ra, true, true); p.pered?(h)
        } }
    }
    // MARK: предметы
    static func listok(_ h: Holst, _ x: Double, _ y: Double) { h.r(x, y, 4, 5, 0xF1EADB); h.r(x + 0.75, y + 1, 2.5, 1.5, 0xC95F3D); h.r(x + 0.75, y + 3, 2.5, 0.75, 0x7C8F4E) }
    static func galka(_ h: Holst, _ x: Double, _ y: Double) { for (a, b, v) in [(0.0, 1.0, 1.0), (0.75, 1.5, 1), (1.5, 0.5, 1.25), (2.25, -0.25, 1.25)] { h.r(x + a, y + b, 0.75, v, BI) } }
    /// Сидит за клавиатурой. Из-за крышки поочерёдно выглядывают плечи.
    static func nout(_ h: Holst, _ t: Double, _ dolgo: Bool) {
        let u = t.truncatingRemainder(dividingBy: dolgo ? 3400 : 2400)
        let pausa = u > (dolgo ? 2600 : 1800), shag = Int(u / (dolgo ? 125 : 90)) % 4
        let v = pausa ? 0.0 : [0,0.5,0,0.5][shag], x = pausa ? 0.5 : -0.5
        for i in [7.0,11,17,21] { h.r(i,18,2,5,RY) }
        h.r(7,7+v,16,12,RY)
        for i in [9.0,19] { h.glaz(i+x, (pausa ? 9 : 10)+v,2,pausa ? 2.5 : 2) }
        for i in 0...1 {
            let dy = pausa ? 0.0 : [0,1.5,0,0][(shag+2*i)%4]
            h.r(i == 0 ? 3 : 22,12+dy,5,4,RY)
            h.r(i == 0 ? 4 : 25,15+dy,1,1,TM)
        }
        for q in Plastika.kryshka { h.r(q.x,q.y,q.w,q.h,q.cvet) }
    }
    /// Обе стороны одинаковы: смотрит на нас, весь корпус подскакивает, ступни вместе.
    static func shag(_ h: Holst, _ t: Double) {
        let n = Int(t*12/1000) % 7, hop = [0.0,0,1,2,1.5,0.5,0][n], lap = [0.0,0.5,0,-1,-0.5,0,0.5][n]
        let y = 7 - hop + (n == 1 || n == 6 ? 0.5 : 0)
        for x in [7.0,11,17,21] { h.r(x,y+11,2,12-y-hop,RY) }
        h.r(7,y,16,12,RY)
        for x in [3.0,23] { h.r(x,y+4+lap,4,4,RY) }
        for x in [9.0,19] { h.glaz(x,y+2,2,2.5) }
    }
    // MARK: сценки
    static func kadr(_ s: Scenka, _ t: Double, _ h: Holst) {
        func po(_ d: Double) -> Double { t.truncatingRemainder(dividingBy: d) }; var p = Poza()
        switch s {
        case .nout, .pishet: nout(h,t,s == .pishet)
        case .tyanetsya: let v = K(t, (0, 0), (500, 1), (1100, 1), (1500, 0)), d = v > 0.9 ? Double(Int(t / 120) % 2) * 0.25 : 0   // проснулся: лапы вверх, привстал, отпустил
            p.y = -0.75 * v; p.la = (0.5 * v, -4.25 * v - d); p.ra = (-0.5 * v, -4.25 * v - d); p.son = t < 1150; p.bl = t > 1300 && t < 1420 ? 0.85 : 0; F(h, p)
        case .reshaet: let u = po(5000), st = u > 1750 && u < 2600 ? Double(Int((u - 1750) / 210) % 2) * 0.75 : 0, ide = u > 3000 && u < 4400, na = u >= 4400
            p.ex = u < 750 ? 0 : 0.75; p.ey = H(u, (0, 0.4), (750, -1), (3000, 0)); p.y = ide ? -0.5 : 0; p.eh = ide ? 3 : 2.2; p.ra = ide ? (-0.5, -3.75) : na ? (0, 0) : (-1, -2 - st)
            p.pered = { h in if ide { h.r(24, 4, 1.25, 5, ZO); h.r(24, 3, 1.25, 1, 0x3A332B) } else if na { h.r(12, 6, 6, 1, ZO); h.r(18, 6, 1, 1, 0x3A332B) } else { h.r(23.75, 5 - st, 1.25, 6, ZO); h.r(23.75, 4 - st, 1.25, 1, 0x3A332B) } }; F(h, p); if ide { h.r(28.5, 4, 1, 3.5, BI); h.r(28.5, 8.5, 1, 1, BI) }
        case .chitaet: let u = po(3000), l = u > 2250 && u < 2500, verh = Int(t / 3000) % 4 == 3 && u < 900
            p.eh = 1.6; p.ey = 1; p.ex = u < 1250 ? K(u, (500, -0.7), (1200, 0.7)) : K(u, (1250, -0.7), (2150, 0.7)); p.la = (5, 5.5); p.ra = (-3, 5.5); p.lw = 2; p.lh = 3; F(h, p)
            h.povernut(verh ? 180 : 0, 15, 18.25) { h.r(9.5, 14, 11, 8.5, l ? 0xD9D0BD : 0xF1EADB); if l { h.r(10 + (u - 2250) / 28, 14, 1.5, 8.5, 0xFFFFFF) } else { for i in 0..<4 { h.r(10.75, 15 + Double(i) * 1.85, [8.5, 7, 8.5, 4.5][i], 0.75, Int(max(0, u - 500) / 750) == i ? 0xC95F3D : 0x8A8274) } } }; h.r(8.25, 17, 2.5, 2.5, TM); h.r(19.25, 17, 2.5, 2.5, TM)
        case .ischet: let u = po(3600), st = u > 2500 && u < 3200, x = K(u, (500, 0), (850, -2.5), (1500, -2.5), (2450, 2.5), (3300, 2.5), (3599, 0))
            p.x = x; p.krupnyjGlaz = true; p.ex = x > 0 ? 0.75 : -0.75; p.ey = 0.3; p.eh = st ? 3 : 2.2; p.la = (0, 3.5); p.rot = x * 1.2; p.pered = { h in h.lupa(10, 10.6, 3.4); h.povernut(40, 7.5, 13) { h.r(6.6, 13.2, 1.5, 4, 0x6E93A3) }; h.r(3.5, 14.75, 3.5, 3.5, RY) }; F(h, p); if st { h.r(26 + x, 4, 1, 3.5, ZO); h.r(26 + x, 8.5, 1, 1, ZO) }
        case .chinit: let u = po(2400), up = u > 833 && u < 1250, ot = u >= 1250 && u < 1700
            p.x = ot ? -1.25 : up ? 0.5 : 0; p.y = up ? 1 : ot ? -0.4 : 0; p.rot = up ? 3 : ot ? -5 : 0; p.eh = up ? 1.2 : 2.4; p.ex = 0.8; p.ey = 0.6; p.ra = (0.5, 2); F(h, p); h.r(29.5, 19.5, 6, 3.5, 0x5C6872); h.r(31.25, 16.5, 2.5, 3, 0x8794A0)
            h.povernut(K(u, (416, 0), (620, -35), (833, -35), (1250, -20), (1330, 25), (2100, 25), (2399, 0)), 32.5, 17.5) { for (x, y, w, v) in [(26.0, 16.75, 5.0, 1.5), (30.5, 15.5, 1.5, 4), (32, 15.5, 2, 1.25), (32, 18.25, 2, 1.25)] { h.r(x, y, w, v, 0xAEBBC8) } }; if ot, u < 1500 { h.r(35.5, 13, 1, 1, ZO); h.r(37, 15.5, 1, 1, ZO) }
        case .proverjaet: let u = po(3600), g = [666.0, 1333, 2000]
            p.x = -2; p.eh = 1.4; p.ex = 0.9; p.ey = 0.3; p.y = g.contains { u >= $0 && u < $0 + 170 } ? 0.6 : 0; p.ra = (H(u, (0, 0), (600, 1.5), (2300, 0)), H(u, (0, 1), (666, -2), (1333, 0.25), (2000, 2.5), (2300, 1))); F(h, p); h.r(27.5, 8.5, 9.5, 12, 0xC7BBA5); h.r(28.25, 9.25, 8, 10.5, 0x26302E); h.r(30.5, 8, 3.5, 1.25, 0x8A8274)
            for (i, x) in g.enumerated() { let y = 10.25 + Double(i) * 3.2; if u >= x { galka(h, 29, y) } else { h.r(29.25, y + 0.75, 1.5, 1.5, 0x55625F) }; h.r(33, y + 1, 2.5, 0.75, 0x7F8E8A) }
        case .lovit: p.la = (0.5, -4.25); p.ra = (-0.5, -4.25); p.ey = -1; p.eh = 3; p.y = K(po(1600), (0, 0), (250, -0.6), (500, 0)); p.pered = { h in h.r(13.5, 14, 3, 1.5, 0x702919) }; F(h, p)
        case .pojmal: let v = H(t, (0, -4.25), (416, -2), (666, 0.5)), d = t < 666 ? 0.5 : 0
            p.y = H(t, (0, 0), (250, 1.4), (416, -0.4), (560, 0)); p.la = (d, v); p.ra = (-d, v); p.ey = t < 250 ? -1 : 0; p.ex = H(t, (0, 0), (700, 1), (2100, 0)); p.bl = t > 1500 && t < 1660 ? 0.85 : 0; if t >= 666, t < 1100 { listok(h, 21.5, t < 850 ? 4 : 5.5) }; F(h, p); if t < 666 { listok(h, 13, t < 250 ? K(t, (0, -9), (166, 0)) : 3) }
        case .gotovo: let l = H(t, (0, 0), (166, -3), (500, 0)); p.y = H(t, (0, 1), (166, -0.75), (333, 1.25), (500, 0)); p.hop = H(t, (0, 0), (166, 2), (230, 3), (333, 0)); p.la = (0, l); p.ra = (0, H(t, (0, l), (700, -2), (850, 0))); p.bl = t > 166 && t < 500 ? 0.6 : 0; F(h, p)
        case .prazdnik: let v = min(1, max(0, (t - 166) / 334)), pad = min(1, max(0, (t - 500) / 500)), l = H(t, (0, 0), (166, -3), (650, 0)); p.y = H(t, (0, 1.25), (166, -0.75), (500, 1.25), (670, 0)); p.hop = K(t, (166, 0), (310, 3), (500, 0)); p.la = (0, l); p.ra = (0, t > 1000 && t < 1450 ? (Int(t / 140) % 2 == 0 ? -3 : -4) : l); p.bl = t > 166 && t < 750 ? 0.65 : 0; F(h, p)
            if t > 166, t < 1150 { for (i, q) in [(-9.0, -6.0), (-5, -8), (5, -8.5), (9, -6)].enumerated() { h.r(15 + q.0 * (0.4 + v), 7 + q.1 * v + pad * 9, 1.25, 1.25, i % 2 == 0 ? ZO : BI) } }
        case .spit: p.y = 3 + H(po(4200), (0, 0), (1700, 0.5), (3400, 0)); p.son = true; p.la = (0, 1.5); p.ra = (0, 1.5); F(h, p); for i in 0..<2 { let u = (t + Double(i) * 2100).truncatingRemainder(dividingBy: 4200); if u > 300, u < 3300 { let x = 25 + Double(Int(u / 600)), y = 8 - Double(Int(u / 500)), a = u < 700 || u > 2700 ? 0.45 : 0.9; for (dx, dy, w) in [(0.0, 0.0, 3.0), (1.5, 0.75, 1.0), (0.75, 1.5, 1), (0, 2.25, 3)] { h.r(x + dx, y + dy, w, 0.75, 0xB9C2F0, a) } } }
        case .zvonit: let u = po(2400); p.rot = K(u, (0, 0), (100, -3), (250, 3), (400, -3), (560, 0)); p.ra = (1.25, -0.25); p.ex = 0.5; let x = u >= 400 && u < 900 ? 26.0 : 25; p.pered = { h in h.r(x, 7, 1.5, 8, BI); h.r(x - 1.75, 7, 2, 2, BI); h.r(x - 1.75, 13, 2, 2, BI) }; F(h, p)
        case .idet: shag(h,t)
        }
    }
}
