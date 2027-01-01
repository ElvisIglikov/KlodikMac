// Рисунок Клодика: квадратики на сетке, каждая часть двигается сама. Персонаж принадлежит Anthropic, здесь он нарисован кодом заново. Всё крутит CoreAnimation: программа в это время спит.
import AppKit

/// Часть тела: снаружи — поза (плавно переезжает), внутри — покачивание по кругу.
final class Chast {
    let poza = CALayer(), hod = CALayer()
    init(_ r: CGRect, _ cvet: CGColor?, opora: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
        for (l, c) in [(poza, nil), (hod, cvet)] { l.anchorPoint = opora; l.bounds = CGRect(origin: .zero, size: r.size); l.backgroundColor = c; l.allowsEdgeAntialiasing = true }
        poza.position = CGPoint(x: r.minX + r.width * opora.x, y: r.minY + r.height * opora.y); hod.position = CGPoint(x: r.width * opora.x, y: r.height * opora.y); poza.addSublayer(hod)
    }
    func vstan(_ t: CATransform3D = CATransform3DIdentity, _ vidno: Float = 1, _ sek: Double) {
        let bylo = (poza.presentation() ?? poza).opacity * (hod.presentation() ?? hod).opacity   // сколько видно вместе: погасшее внутри не вспыхивает при уходе
        for (l, nov) in [(poza, t), (hod, CATransform3DIdentity)] {
            let bt = (l.presentation() ?? l).transform; l.removeAllAnimations(); l.transform = nov
            if sek > 0, !CATransform3DEqualToTransform(bt, nov) { let p = CABasicAnimation(keyPath: "transform"); p.fromValue = NSValue(caTransform3D: bt); p.duration = sek; p.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut); l.add(p, forKey: "poza") }
        }
        hod.opacity = 1; poza.opacity = vidno
        if sek > 0, bylo != vidno { let p = CABasicAnimation(keyPath: "opacity"); p.fromValue = bylo; p.duration = sek; poza.add(p, forKey: "vidno") }
    }
    /// Круг: значения → время круга. razy 0 — без конца.
    func krug(_ put: String, _ v: [Double], _ sek: Double, _ vremena: [Double]? = nil, sdvig: Double = 0, razy: Float = 0, cherez: Double = 0.35, plavno: Bool = true, kadrov: Float = 15) {
        let a = CAKeyframeAnimation(keyPath: put); a.values = v; a.keyTimes = vremena.map { $0.map { NSNumber(value: $0) } }; a.duration = sek; a.repeatCount = razy == 0 ? .infinity : razy
        a.timingFunctions = plavno ? Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: v.count - 1) : nil
        a.beginTime = hod.convertTime(CACurrentMediaTime(), from: nil) + cherez; a.timeOffset = sdvig; a.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: kadrov, preferred: kadrov); hod.add(a, forKey: put)
    }
}

final class Figura {
    static let POLE = CGSize(width: 200, height: 130)              // поле рисунка: 5 единиц — клетка
    static let TELO = CGRect(x: 40, y: 10, width: 120, height: 80)   // сам Клодик внутри поля
    static let OKNO = CGSize(width: 300, height: 150)              // окно шире поля: предметы справа, «!» сверху
    let koren = CALayer(), klod = CALayer(), znachok = CALayer(), scena = Scena()
    let vzor = Vzor()
    private let vzglyad = CALayer()
    private var poslednijZhest = -1, zhestDo = 0.0, pik = 0.22, proshlyj = 0.0
    private var sistemnoTiho = false
    private var poTekstu = false, morgnul = 0
    var vid = Vid.pokoj; var tiho = false { didSet { sistemnoTiho = tiho && NSWorkspace.shared.accessibilityDisplayShouldReduceMotion } }; private var zhizn: Timer?
    private let ryzhij = Holst.c(Scena.RY), chern = Holst.c(Scena.CH)
    private let ves, tulovo, levaya, pravaya, glaza, morgL, morgR, ten, rot, list, stroka: Chast
    private var nogi = [Chast](), tochki = [Chast](), sny = [Chast]()

    init() {
        let vse = CGRect(origin: .zero, size: Self.POLE)
        ten = Chast(CGRect(x: 55, y: 5, width: 90, height: 8), CGColor(gray: 0, alpha: 0.13)); ten.hod.cornerRadius = 4
        ves = Chast(vse, nil, opora: CGPoint(x: 0.5, y: 0.077))
        tulovo = Chast(Plastika.telo, nil, opora: CGPoint(x: 0.5, y: 0))
        levaya = Chast(Plastika.leva, ryzhij, opora: CGPoint(x: 0.9, y: 0.5)); pravaya = Chast(Plastika.prava, ryzhij, opora: CGPoint(x: 0.1, y: 0.5))
        glaza = Chast(Plastika.glaza, nil)
        morgL = Chast(Plastika.glazL, chern); morgR = Chast(Plastika.glazR, chern)
        rot = Chast(Plastika.rot, Holst.c(Plastika.usta), opora: CGPoint(x: 0.5, y: 0.75))
        list = Chast(CGRect(x: 66, y: 11, width: 68, height: 42), CGColor(srgbRed: 1, green: 0.97, blue: 0.87, alpha: 1), opora: CGPoint(x: 0.5, y: 0)); list.hod.cornerRadius = 3
        stroka = Chast(CGRect(x: 8, y: 31, width: 52, height: 5), CGColor(srgbRed: 0.70, green: 0.30, blue: 0.18, alpha: 1), opora: .zero)
        koren.anchorPoint = .zero; koren.bounds = vse; klod.frame = vse; koren.addSublayer(klod); koren.addSublayer(scena.sloj); koren.addSublayer(znachok)
        klod.addSublayer(ten.poza); klod.addSublayer(ves.poza)
        for r in Plastika.nogi { let n = Chast(r, ryzhij, opora: CGPoint(x: 0.5, y: 0)); nogi.append(n); ves.hod.addSublayer(n.poza) }
        ves.hod.addSublayer(tulovo.poza)
        tulovo.hod.addSublayer(levaya.poza); tulovo.hod.addSublayer(pravaya.poza)
        let brjuho = CALayer(); brjuho.frame = CGRect(x: 0, y: 0, width: 80, height: 60); brjuho.backgroundColor = ryzhij; tulovo.hod.addSublayer(brjuho); vzglyad.frame = tulovo.hod.bounds; tulovo.hod.addSublayer(vzglyad); vzglyad.addSublayer(glaza.poza)
        tulovo.hod.addSublayer(rot.poza); for g in [morgL, morgR] { glaza.hod.addSublayer(g.poza) }
        for i in 0..<4 { let l = CALayer(); l.frame = CGRect(x: 8, y: 31 - Double(i) * 8, width: [40, 52, 46, 28][i], height: 5); l.backgroundColor = CGColor(gray: 0.24, alpha: 0.35); list.hod.addSublayer(l) }
        list.hod.addSublayer(stroka.poza); ves.hod.addSublayer(list.poza)
        for i in 0..<3 { let r = 3.0 + Double(i), b = Chast(CGRect(x: 141 + Double(i) * 10, y: 88 + Double(i) * 7, width: r * 2, height: r * 2), CGColor(gray: 1, alpha: 0.96)); b.hod.cornerRadius = r; b.hod.borderWidth = 1.5; b.hod.borderColor = CGColor(gray: 0.15, alpha: 0.5); tochki.append(b); klod.addSublayer(b.poza) }
        for i in 0..<3 { let b = Chast(CGRect(x: 138, y: 80, width: 18, height: 20), nil); b.hod.addSublayer(Self.tekst("z", 13 + Double(i), CGColor(srgbRed: 0.45, green: 0.55, blue: 0.9, alpha: 1), CGSize(width: 18, height: 20))); sny.append(b); klod.addSublayer(b.poza) }
        znachok.isHidden = true; znachok.bounds = CGRect(x:0,y:0,width:60,height:55); znachok.position = CGPoint(x:150,y:117.5)
        scena.prosnulsya = { [weak self] in self?.igraj(nil) }
        lico(.pokoj, srazu: true)
    }
    static func tekst(_ s: String, _ r: Double, _ c: CGColor, _ raz: CGSize) -> CATextLayer {
        let t = CATextLayer(); t.string = s; t.font = Shrift.nash(r, .heavy); t.fontSize = r; t.foregroundColor = c; t.alignmentMode = .center; t.contentsScale = 5; t.frame = CGRect(origin: .zero, size: raz); return t
    }
    func masshtab(_ m: CGFloat, _ ekran: CGFloat) { koren.transform = CATransform3DMakeScale(m, m, 1); scena.masshtab(m); vzor.start(self); }
    /// Сценка вместо обычного лица; nil — обычное.
    func igraj(_ s: Scenka?) {
        if s == .spit { vzor.sbros(srazu:true) }
        scena.tiho = tiho; scena.idi(s,vid:vid); CATransaction.begin(); CATransaction.setDisableActions(true); klod.isHidden = scena.risunok != nil; CATransaction.commit()
    }

    func lico(_ v: Vid, srazu: Bool = false) {
        let staryj = vid; vid = v; poTekstu = false; let s = srazu || tiho ? 0 : 0.4
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        if tiho || v == .spit { vzor.sbros(srazu:true) }
        if staryj == .pishet || v == .pishet || scena.risunok == .tyanetsya { igraj(scena.ta) }
        func sdvig(_ x: Double, _ y: Double) -> CATransform3D { CATransform3DMakeTranslation(x, y, 0) }
        func ugol(_ g: Double) -> CATransform3D { CATransform3DMakeRotation(g * .pi / 180, 0, 0, 1) }
        func m(_ x: Double, _ y: Double) -> CATransform3D { CATransform3DMakeScale(x, y, 1) }
        let son = v == .spit, cht = v == .chitaet
        ten.vstan(son ? m(1.12, 1) : m(1, 1), 1, s); ves.vstan(m(1, 1), 1, s)
        tulovo.vstan(son ? sdvig(0, -13) : sdvig(0, 0), 1, s)
        nogi.forEach { $0.vstan(son ? m(1, 0.45) : m(1, 1), 1, s) }
        levaya.vstan(cht ? CATransform3DTranslate(ugol(38), 3, 0, 0) : son ? ugol(16) : ugol(0), 1, s)
        pravaya.vstan(cht ? CATransform3DTranslate(ugol(-38), -3, 0, 0) : son ? ugol(-16) : v == .dumaet ? ugol(42) : ugol(0), 1, s)
        glaza.vstan(v == .dumaet ? sdvig(4, 5) : cht ? sdvig(0, -3) : sdvig(0, 0), 1, s)
        // Прищур: веки прикрыты, внутренние углы ниже — сосредоточен
        for (g, k) in [(morgL, -1.0), (morgR, 1.0)] { g.vstan(son ? m(1.2, 0.17) : cht ? CATransform3DConcat(m(1.2, 0.4), ugol(8 * k)) : v == .dumaet ? CATransform3DConcat(m(1.12, 0.55), ugol(6 * k)) : m(1, 1), 1, s) }
        list.vstan(cht ? m(1, 1) : m(0.9, 0.05), cht ? 1 : 0, s); stroka.vstan(m(1,1),1,0)
        rot.vstan(m(1, 1), v == .govorit ? 1 : 0, s == 0 ? 0 : 0.12); zakrojRot();
        tochki.forEach { $0.vstan(v == .dumaet ? m(1, 1) : m(0.3, 0.3), v == .dumaet ? 1 : 0, s) }
        for (i, b) in sny.enumerated() { b.vstan(sdvig(Double(i) * 10, Double(i) * 9), son ? 1 : 0, s) }
        if tiho || son { zhizn?.invalidate(); zhizn = nil }; guard !tiho else { return }

        // Каждый кадр движения рисует оконный сервер Мака, поэтому Клодик не шевелится без остановки: вздохнул, моргнул, глянул — и стоит
        if son { tulovo.krug("transform.scale.y", [1, 1.05, 1], 4.6, kadrov: 10) } else if zhizn == nil { zhivi() }
        switch v {
        case .pokoj, .slushaet, .pishet: break
        case .spit:
            for (i, b) in sny.enumerated() {
                b.poza.transform = CATransform3DIdentity; let t = Double(i) * 1.5
                b.krug("transform.translation.y", [0, 26], 4.5, sdvig: t, plavno: false, kadrov: 12); b.krug("transform.translation.x", [0, 7, 10, 22], 4.5, sdvig: t, kadrov: 12); b.krug("opacity", [0, 0.9, 0.9, 0], 4.5, [0, 0.2, 0.6, 1], sdvig: t, kadrov: 12)
            }
        case .dumaet:
            for (i, b) in tochki.enumerated() { b.krug("transform.translation.y", [0, 4, 0], 1.8, sdvig: 1.8 - Double(i) * 0.3) }
            ves.krug("transform.rotation.z", [0, 0.025, 0], 4)
        case .chitaet:   // глаза идут по строке, строка под ними спускается
            if vzor.cel == .zero { poStrokam() }
            stroka.krug("transform.translation.y", [0, 0, -8, -8, -16, -16, -24, -24, 0], 6.4, [0, 0.21, 0.25, 0.46, 0.5, 0.71, 0.75, 0.96, 1], kadrov: 12)
        case .govorit: break
        }
    }
    private func poStrokam() {
        glaza.krug("transform.translation.x", [-5, 5, -5, 5, -5, 5, -5, 5, -5], 6.4, [0, 0.21, 0.25, 0.46, 0.5, 0.71, 0.75, 0.96, 1], kadrov: 12)
    }
    func sdvigGlaz(_ p: CGPoint, _ srazu: Bool) {
        if p != .zero { glaza.hod.removeAnimation(forKey:"transform.translation.x") }
        else if !srazu && vid == .chitaet && !tiho { poStrokam() }
        let ot = (vzglyad.presentation() ?? vzglyad).transform
        CATransaction.begin(); CATransaction.setDisableActions(true)
        vzglyad.removeAnimation(forKey:"vzor"); vzglyad.transform = CATransform3DMakeTranslation(5*p.x,-5*p.y,0)
        if !srazu {
            let a = CABasicAnimation(keyPath:"transform"); a.fromValue = NSValue(caTransform3D:ot)
            a.duration = 0.16; a.timingFunction = CAMediaTimingFunction(name:.easeOut); vzglyad.add(a,forKey:"vzor")
        }
        CATransaction.commit()
    }
    /// Одно короткое движение раз в 3–6 секунд: моргнуть, вздохнуть, глянуть в сторону.
    private func zhivi() {
        zhizn?.invalidate()
        zhizn = Timer.scheduledTimer(withTimeInterval: .random(in: 2.5...5.9), repeats: false) { [weak self] _ in
            guard let self, !tiho else { return }; let v = vid, c = Int.random(in: 0..<7)
            morgnul += 1; let morg = c == 0 ? [1.0, 0.08, 1, 0.08, 1] : [1.0, 0.08, 1]; for g in [morgL, morgR] { g.krug("transform.scale.y", morg, Double(morg.count) * 0.07, razy: 1, cherez: 0, kadrov: 30) }
            if v == .govorit && poTekstu { mahni(Int.random(in:1...3)); return zhivi() }
            if c > 2 { tulovo.krug("transform.scale.y", [1, 1.03, 1], 1.8, razy: 1, cherez: 0.2, kadrov: 12) }
            if c == 4 || c == 1, v == .pokoj, vzor.cel == .zero { let k = c == 4 ? 5.0 : -5; glaza.krug("transform.translation.x", [0, k, k, 0], 1.6, [0, 0.12, 0.88, 1], razy: 1, cherez: 0.3, kadrov: 15) }
            if c == 6, v == .pokoj || v == .slushaet || v == .govorit { ves.krug("transform.translation.x", [0, 2.5, 2.5, 0], 2.4, [0, 0.25, 0.75, 1], razy: 1, cherez: 0.2, kadrov: 15); nogi[3].krug("transform.scale.y", [1, 0.72, 1, 1], 1.0, [0, 0.3, 0.6, 1], razy: 1, cherez: 0.3, kadrov: 15) }   // переступил с ноги на ногу
            zhivi()
        }
        zhizn?.tolerance = 0.08
    }
    /// Рот идёт за словами: когда и насколько открыт — считает Rech по гласным. Пусто — слов не видно, но Клод говорит: просто шевелит ртом.
    func govori(_ r: [(Double, Double)], _ dlina: Double, proshlo: Double) {
        guard vid == .govorit, !sistemnoTiho, !tiho else { return }
        if !poTekstu && !tiho { mahni(r.isEmpty ? 3 : 1) }; poTekstu = true
        let a = CAKeyframeAnimation(keyPath: "transform.scale.y"), shkala = Plastika.slog; a.calculationMode = .discrete
        if r.isEmpty { a.values = Plastika.bezSlov; a.duration = Plastika.fraza; a.repeatCount = .infinity }
        else { let k = r.filter { $0.0 < dlina }; a.values = [Plastika.zakryt] + k.map { shkala($0.1) } + [Plastika.zakryt]; a.keyTimes = ([0] + k.map { $0.0 / dlina } + [1]).map { NSNumber(value: $0) }; a.duration = dlina; a.beginTime = rot.hod.convertTime(CACurrentMediaTime(), from: nil) - proshlo }
        CATransaction.begin(); CATransaction.setDisableActions(true); rot.hod.transform = CATransform3DMakeScale(1, Plastika.zakryt, 1); rot.hod.add(a, forKey: "rot"); CATransaction.commit()
    }
    /// Рот по силе голоса — когда её слышно.
    func rotNa(_ g: Double) {
        guard vid == .govorit, !sistemnoTiho else { return }
        let t = CACurrentMediaTime()
        pik = max(0.08,pik*0.972,g); poTekstu = false
        otkroj(g < 0.024 ? 0 : sqrt(min(1,g/pik)))
        if g > 0.7*pik && g-proshlyj > 0.3*pik && t >= zhestDo { mahni(Int.random(in:1...3)) }
        proshlyj = g
    }
    /// На росте 22 точки раскрытый рот — 5,5 × 4,4 точки. Даже в тихом виде.
    func otkroj(_ dolya: Double) {
        guard !sistemnoTiho else { return }
        let v = CATransform3DMakeScale(1, Plastika.zakryt + (1-Plastika.zakryt) * dolya, 1)
        guard !CATransform3DEqualToTransform(rot.hod.transform, v) || rot.hod.animation(forKey: "rot") != nil else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); rot.hod.removeAllAnimations(); rot.hod.transform = v; CATransaction.commit()
    }
    func mahni(_ r: Int) {
        guard !tiho else { return }
        var i = r-1 + (Bool.random() ? 3 : 0)
        if i == poslednijZhest { i = (i+3)%6 }; poslednijZhest = i
        let z = Zhest.vse[i]; zhestDo = CACurrentMediaTime() + .random(in:1.5...4)
        func dv(_ ch:Chast, _ os:String, _ v:Double, _ ot:Double = 0) {
            ch.krug("transform."+os, Zhest.volna(v,ot:ot), z.sek, Zhest.vremena, razy:1, cherez:0, kadrov:30)
        }
        dv(levaya,"rotation.z",z.lev); dv(pravaya,"rotation.z",z.prav)
        dv(tulovo,"rotation.z",z.naklon); dv(tulovo,"scale.y",z.kivok,1)
    }
    private func zakrojRot() { rot.hod.transform = CATransform3DMakeScale(1, Plastika.zakryt, 1) }
    static let ZAPAS = CGRect(x:24,y:5,width:156,height:140)
    private var znak: Mik?
    func mikrofon(_ v: Mik?, _ m: CGFloat) {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        znachok.isHidden = v == nil
        guard let v, v != znak else { return }; znak = v
        znachok.sublayers = []
        for q in Plastika.tablichka(v != .vykl) {
            let l = CALayer(); l.backgroundColor = Holst.c(q.cvet)
            l.frame = CGRect(x:(q.x-19)*5,y:(6-q.y-q.h)*5,width:q.w*5,height:q.h*5)
            znachok.addSublayer(l)
        }
    }
}
