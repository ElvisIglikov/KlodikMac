// Вид канала — одно облачко с хвостиком к Клодику, сбоку от него, по нижней линии; ходит вместе с ним, у края экрана переходит на другую сторону. Только рисует поля Kanal и зовёт его дела.
// Без мыши — последняя реплика Claude, до двух строк, через `Mera.tishina` её нет. Кнопки — при наведении, в том же блоке. Беда (микрофон выключен, связь пропала) видна всегда.
// Правки вида — в этом файле: размеры в Mera, цвета в Kraski, что когда видно — в risuj().
import AppKit

/// Что делает Клодик прямо сейчас — для кадров зверька.
enum Nastroj: String { case pokoj, slushaet, govorit, dumaet, rabotaet, pojmal, spit, gotovo }

protocol KanalVid: AnyObject {
    var okna: [NSWindow] { get }                 // все окна вида: для проб и невидимого режима
    var otkryt: Bool { get set }                 // чат развёрнут
    var nadBroskom: Bool { get set }             // над Клодиком держат файл
    var slovaVidno: Bool { get set }             // настройка «Слова всегда»: последний ответ виден и без звонка
    var nastrojki: (() -> Void)? { get set }     // шестерёнка
    var escNuzhen: ((Bool) -> Void)? { get set } // Esc сейчас наш: звоним или мышь над открытым чатом
    var skryt: Bool { get set }                  // открыт пульт: блок не показывать
    var sprava: CGFloat { get set }              // сколько места справа от Клодика занято сценкой
    var lovit: String { get }                    // ловит ли блок мышь: «oblako» или пусто — щелчок уходит тому, что под ними
    func ramki(u: NSRect) -> [NSRect]            // где стоял бы блок, стой Клодик здесь
    func nadKnopkoj(_ p: NSPoint, _ zapas: CGFloat) -> Bool
    func skvoz(_ p: NSPoint)                     // курсор здесь: ловить мышь или пропускать
    func risuj()                                 // поля Kanal переменились
    func vstan(u: NSRect, na: NSRect)            // Клодик сдвинулся: где он и какой экран
    func nastroj(_ n: Nastroj)
}

enum Mera {
    static let shiroko: CGFloat = 520, chat: CGFloat = 560, radius: CGFloat = 20, pole: CGFloat = 18, zazor: CGFloat = 1, hvost: CGFloat = 13, vysota: CGFloat = 48, slova: CGFloat = 460, storona: CGFloat = 660, ten: CGFloat = 0.4      // ten — затемнение стекла: меньше — прозрачнее, но на белом слова хуже видно
    static let krug: CGFloat = 34, shag: CGFloat = 42, rostVZvonke = 60.0, tishina = 6.0      // tishina — столько секунд видны слова; storona — столько места нужно справа, иначе блок слева
    static var bukvy = 24.0       // «Размер текста»: слова Claude на звонке; остальные слова — в той же доле
    static func b(_ r: Double) -> CGFloat { max(17, (r * bukvy / 24).rounded()) }
    static var krupno: CGFloat { max(24, b(24)) }      // последняя реплика: читают и с телевизора
}
struct Kraski {
    let fon, podlozhka, tekst, vtoroj, est, beda, slovaBedy, estSlova: NSColor
    static func c(_ h: Int) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
    static let tem = Kraski(fon: c(0x1F1E1C), podlozhka: NSColor(white: 1, alpha: 0.17), tekst: .white, vtoroj: c(0xDDD7CC), est: c(0x1F7A45), beda: c(0xC93A32), slovaBedy: c(0xFF9A8F), estSlova: c(0x7FDDA6))
    static var seychas: Kraski { tem }   // стекло тёмное при любой теме: под ним может быть и белое
}

/// Кнопка нового вида: круг, пилюля или одни слова.
final class Kn: NSButton {
    enum Vid { case krug, pilyulya, slova }
    var vid = Vid.slova, znak = "", slovo = "", fon = NSColor.clear, cvet = NSColor.white, slovoCvet = NSColor.white, razmer: CGFloat = 17, delo: (() -> Void)?, podpis = ""; private var nad = false
    override init(frame: NSRect) { super.init(frame: frame); isBordered = false; title = ""; target = self; action = #selector(nazhali); focusRingType = .none; addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)) }
    required init?(coder: NSCoder) { nil }
    @objc func nazhali() { PodMyshju.uberi(); delo?() }
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
    override func mouseEntered(with _: NSEvent) { nad = true; PodMyshju.nad(self) { [weak self] in self?.podpis ?? "" }; needsDisplay = true }
    override func mouseExited(with _: NSEvent) { nad = false; PodMyshju.uberi(self); needsDisplay = true }
    func stav(_ v: Vid, _ z: String, _ s: String, fon f: NSColor = .clear, cvet c: NSColor = .white, slovo sc: NSColor? = nil, mozhno: Bool = true, vsluh: String? = nil) { vid = v; znak = z; slovo = s; fon = f; cvet = c; slovoCvet = sc ?? c; isEnabled = mozhno; setAccessibilityLabel(vsluh ?? s); podpis = v == .krug ? vsluh ?? s : ""; needsDisplay = true }
    private var nadpis: NSAttributedString { NSAttributedString(string: slovo, attributes: [.font: Shrift.nash(razmer, .semibold), .foregroundColor: slovoCvet]) }
    private func kartinka(_ r: CGFloat) -> NSImage? { znak.isEmpty ? nil : NSImage(systemSymbolName: znak, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: r, weight: .semibold).applying(.init(paletteColors: [cvet]))) }
    var svoyaShirina: CGFloat { (kartinka(razmer).map { $0.size.width + (slovo.isEmpty ? 0 : 9) } ?? 0) + (slovo.isEmpty ? 0 : nadpis.size().width) + (vid == .pilyulya ? 36 : 8) }
    override func draw(_: NSRect) {
        let alfa: CGFloat = isEnabled ? 1 : 0.45; NSGraphicsContext.current?.cgContext.setAlpha(alfa)
        let r = vid == .krug ? NSRect(x: (bounds.width - Mera.krug) / 2, y: (bounds.height - Mera.krug) / 2, width: Mera.krug, height: Mera.krug) : bounds, p = vid == .krug ? NSBezierPath(ovalIn: r) : NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16)
        if vid != .slova { fon.setFill(); p.fill() }; if isHighlighted { NSColor(white: 0, alpha: 0.22).setFill(); p.fill() } else if nad, isEnabled { NSColor(white: 0.5, alpha: 0.2).setFill(); p.fill() }
        func ris(_ i: NSImage, _ x: CGFloat, _ y: CGFloat) { i.draw(in: NSRect(x: x, y: y, width: i.size.width, height: i.size.height), from: .zero, operation: .sourceOver, fraction: alfa, respectFlipped: true, hints: nil) }
        let n = nadpis, s = n.size()
        if vid == .krug { if let i = kartinka(15) { ris(i, r.midX - i.size.width / 2, r.midY - i.size.height / 2) }; return }
        var x = (bounds.width - svoyaShirina) / 2 + (vid == .pilyulya ? 18 : 4); if let i = kartinka(razmer) { ris(i, x, (bounds.height - i.size.height) / 2); x += i.size.width + 9 }
        if !slovo.isEmpty { n.draw(at: NSPoint(x: x, y: (bounds.height - s.height) / 2)) }
    }
}

/// Облачко, как в комиксах, из стекла: хвостик сбоку, к Клодику. Стекло — размытое то, что под окном (видно свечение), поверх него затемнение, чтобы слова читались и на белом, и светлая кромка. Щелчок по словам — открыть чат.
final class Tuchka: NSView {
    final class Kromka: NSView {   // затемнение и кромка: над стеклом, под словами
        var put: CGPath?; override var isFlipped: Bool { true }; override func hitTest(_: NSPoint) -> NSView? { nil }
        override func draw(_: NSRect) {
            guard let put, let g = NSGraphicsContext.current?.cgContext else { return }; g.addPath(put); g.setFillColor(CGColor(gray: 0.04, alpha: Mera.ten)); g.fillPath()
            g.addPath(put); g.clip(); g.addPath(put); g.setStrokeColor(CGColor(gray: 1, alpha: 0.42)); g.setLineWidth(2); g.strokePath()   // половина линии срезана краем: выходит 1 точка
        }
    }
    let steklo = NSVisualEffectView(), kromka = Kromka(); private var bylo = ""
    var shchelk: (() -> Void)?, hvostSprava = false, hvostY: CGFloat = 24   // Клодик справа — хвостик справа; hvostY — от верха облачка
    override init(frame: NSRect) { super.init(frame: frame); steklo.material = .hudWindow; steklo.blendingMode = .behindWindow; steklo.state = .active; steklo.appearance = NSAppearance(named: .darkAqua); addSubview(steklo); addSubview(kromka) }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    /// Слова и кнопки — без стекла и кромки.
    var svoi: [NSView] { subviews.filter { $0 !== steklo && $0 !== kromka } }
    /// Форма стекла — под нынешний размер и хвостик.
    func forma() {
        let k = "\(bounds.size) \(hvostSprava) \(hvostY)"; guard k != bylo, bounds.width > 40 else { return }; bylo = k; steklo.frame = bounds; kromka.frame = bounds
        let h = Mera.hvost, t = CGRect(x: hvostSprava ? 0 : h, y: 0, width: bounds.width - h, height: bounds.height), r = min(Mera.radius, t.height / 2), y = min(max(hvostY, 15), t.height - 13), osn = hvostSprava ? t.maxX - 10 : t.minX + 10, q = CGMutablePath()
        q.move(to: CGPoint(x: osn, y: y - 10)); q.addLine(to: CGPoint(x: hvostSprava ? bounds.maxX : 0, y: y + 5)); q.addLine(to: CGPoint(x: osn, y: y + 10)); q.closeSubpath()
        let p = CGPath(roundedRect: t, cornerWidth: r, cornerHeight: r, transform: nil).union(q); kromka.put = p; kromka.needsDisplay = true
        steklo.maskImage = NSImage(size: bounds.size, flipped: true) { _ in guard let g = NSGraphicsContext.current?.cgContext else { return false }; g.addPath(p); g.setFillColor(.black); g.fillPath(); return true }
    }
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
    override func mouseUp(with _: NSEvent) { shchelk?() }
}

final class Oblako: KanalVid {
    private unowned let k: Kanal
    let okno = Panel(NSSize(width: Mera.slova, height: Mera.vysota)), tucha = Tuchka()
    let pozvonit = Kn(), mik = Kn(), golos = Kn(), trubka = Kn(), shest = Kn(), krest = Kn(), vstavit = Kn(), ubrat = Kn(), plashka = Kn(), zakryt = Kn()
    private let vremya = Oblako.nadpis(1), slysh = Oblako.nadpis(1), melko = Oblako.nadpis(2), glavnoe = Oblako.nadpis(7), kartochka = Oblako.nadpis(1)
    private var u = NSRect.zero, na = NSRect.zero, sek: Timer?, budil: Timer?, otvetId = "", replikaId = "", svezhDo = 0.0, raskryt = false, stoitSleva = false, lovitOblako = false, bylZvonok = false, mysh = NSPoint(x: -1e5, y: -1e5), esc = false, y: CGFloat = 0, w: CGFloat = 0
    var nastrojki: (() -> Void)?, escNuzhen: ((Bool) -> Void)?
    var otkryt = false { didSet { if otkryt != oldValue { risuj() } } }
    var sprava: CGFloat = 0
    var skryt = false { didSet { if skryt != oldValue { risuj() } } }
    var nadBroskom = false { didSet { if nadBroskom != oldValue { risuj() } } }
    var slovaVidno = true { didSet { if slovaVidno != oldValue { risuj() } } }
    var okna: [NSWindow] { [okno] }

    private static func nadpis(_ strok: Int) -> NSTextField { let t = strok == 1 ? NSTextField(labelWithString: "") : NSTextField(wrappingLabelWithString: ""); t.maximumNumberOfLines = strok; t.isSelectable = false; t.lineBreakMode = strok == 1 ? .byTruncatingTail : .byWordWrapping; t.cell?.truncatesLastVisibleLine = true; return t }
    init(_ k: Kanal) {
        self.k = k; okno.contentView = tucha
        ([vremya, slysh, shest, krest, melko, glavnoe, kartochka, vstavit, ubrat, plashka, pozvonit, mik, golos, trubka, zakryt] as [NSView]).forEach(tucha.addSubview)
        pozvonit.delo = { [weak k] in guard let k else { return }; k.zvonyu ? k.polozhit() : k.pozvonit() }; mik.delo = { [weak k] in if k?.tolkoChto == false { k?.mikrofon() } }; golos.delo = { [weak k] in if k?.tolkoChto == false { k?.golos() } }; zakryt.delo = { [weak k] in k?.zakryt() };   // только что здесь была «Отмена» — щелчок метил в неё
        trubka.delo = { [weak k] in k?.polozhit() }
        krest.delo = { [weak self] in self?.otkryt = false }; shest.delo = { [weak self] in self?.nastrojki?() }; vstavit.delo = { [weak k] in k?.vstavit() }; ubrat.delo = { [weak k] in k?.ubratFajl() }
        tucha.shchelk = { [weak self] in self?.otkryt = true }
    }
    func nastroj(_: Nastroj) {}
    private func escSverit() { let n = k.zvonyu || (otkryt && okno.isVisible && okno.frame.contains(mysh)); if n != esc { esc = n; escNuzhen?(n) } }
    static func chasy(_ s: Int) -> String { s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60) }
    private func tikat() { vremya.stringValue = Oblako.chasy(max(0, Int((k.poteryan ? k.videlKogda : Date().timeIntervalSince1970) - k.z.nachalo))) }

    /// Поставить строку под предыдущей.
    private func polozhi(_ t: NSTextField, _ s: String, _ r: CGFloat, _ c: NSColor, _ zhir: NSFont.Weight = .regular, strok: Int, posle: CGFloat = 8) {
        t.isHidden = s.isEmpty; guard !s.isEmpty else { return }; t.font = Shrift.nash(r, zhir); t.textColor = c; t.maximumNumberOfLines = strok; let voz = strok > 1 ? (r * 0.13).rounded() : 0, ps = NSMutableParagraphStyle(); ps.lineSpacing = voz; ps.lineBreakMode = strok == 1 ? .byTruncatingTail : .byWordWrapping
        t.attributedStringValue = NSAttributedString(string: s, attributes: [.font: t.font!, .foregroundColor: c, .paragraphStyle: ps])
        let shir = w - 2 * Mera.pole, odna = ("Ау" as NSString).size(withAttributes: [.font: t.font!]).height, h = min(t.sizeThatFits(NSSize(width: shir, height: 2000)).height, (odna + voz) * CGFloat(strok) + 4); t.frame = NSRect(x: Mera.pole - 2, y: y, width: shir + 4, height: h.rounded(.up)); y += h.rounded(.up) + posle
    }
    /// Беда звонка — видна всегда, пока не пройдёт.
    private var bedaZvonka: (slova: String, znak: String)? {
        let z = k.z; guard z.idet else { return nil }
        if k.poteryan { return ("Связь пропала. Не вижу звонок", "wifi.slash") }; if !z.svyaz { return ("Связь пропала", "wifi.slash") }
        guard k.delo.isEmpty else { return nil }; return z.mik == false ? ("Микрофон выключен", raskryt || otkryt ? "" : "mic.slash.fill") : nil   // не знаем — молчим: ложная тревога хуже. Рядом кнопка со значком — второй не нужен
    }
    /// Кнопки, что сейчас к месту, одними значками.
    private func knopki(_ c: Kraski) -> [Kn] {
        let z = k.z, zhdu = !k.delo.isEmpty
        if !z.idet { guard k.zvonki else { return [] }; pozvonit.stav(.krug, zhdu ? "phone.down.fill" : "phone.fill", "", fon: zhdu ? c.beda : c.est, mozhno: !zhdu || k.zvonyu, vsluh: k.zvonyu ? "Отмена" : zhdu ? "Подожди…" : "Позвонить"); return [pozvonit] }
        trubka.stav(.krug, "phone.down.fill", "", fon: c.beda, mozhno: !zhdu, vsluh: "Положить")
        if k.poteryan { zakryt.stav(.krug, "xmark", "", fon: c.podlozhka, cvet: c.tekst, vsluh: "Закрыть"); return [trubka, zakryt] }   // звонка не видно: можно попробовать положить, можно просто убрать с экрана
        mik.stav(.krug, z.mik == false ? "mic.slash.fill" : "mic.fill", "", fon: z.mik == false ? .white : c.podlozhka, cvet: z.mik == false ? c.beda : c.tekst, mozhno: !zhdu, vsluh: z.mik == false ? "Включить микрофон" : "Выключить микрофон")
        golos.stav(.krug, z.golos == false ? "speaker.slash.fill" : "speaker.wave.2.fill", "", fon: z.golosEst && z.golos == false ? .white : c.podlozhka, cvet: !z.golosEst ? c.vtoroj : z.golos == false ? c.beda : c.tekst, mozhno: z.golosEst && !zhdu, vsluh: z.golos == false ? "Включить голос Claude" : "Выключить голос Claude")
        return z.mik == nil ? [golos, trubka] : [mik, golos, trubka]
    }
    private func stavPlashku(_ b: (slova: String, znak: String), _ c: Kraski) { plashka.razmer = 20; plashka.stav(.pilyulya, b.znak, b.slova, fon: c.beda, cvet: .white); plashka.isHidden = false }
    func risuj() {
        guard !skryt else { okno.orderOut(nil); return }
        let c = Kraski.seychas, zv = k.z.idet, t = CACurrentMediaTime(); escSverit(); tucha.svoi.forEach { $0.isHidden = true }
        // Новые слова Claude видны `tishina` секунд. Ответ, что пришёл первым после запуска, — старый
        let r = zv ? k.repliki.last(where: \.klod)?.id ?? "" : replikaId, novaya = r != replikaId && !r.isEmpty, novyj = k.otvetId != otvetId && !otvetId.isEmpty && !zv; replikaId = r; otvetId = k.otvetId; if zv != bylZvonok { bylZvonok = zv; svezhDo = 0 }
        if novaya || novyj { svezhDo = t + Mera.tishina; budil?.invalidate(); budil = Timer.scheduledTimer(withTimeInterval: Mera.tishina + 0.05, repeats: false) { [weak self] _ in self?.risuj() } }
        // Слова Claude важнее любых подсказок: карточка файла, ошибка и «Выключаю…» ждут, пока реплика видна. Под мышью карточка с кнопками — сразу
        let vidno = otkryt || nadBroskom || k.fajl != .net && !(zv && t < svezhDo && !raskryt) ? bolshoj(c) : strokoj(c, svezho: t < svezhDo)
        if vidno { stoitSleva = sleva; tucha.hvostSprava = stoitSleva; if !stoitSleva { tucha.svoi.forEach { if !$0.isHidden { $0.frame.origin.x += Mera.hvost } } }; okno.setContentSize(NSSize(width: w + Mera.hvost, height: y)); mesto(); tucha.forma(); okno.invalidateShadow(); if !okno.isVisible { okno.orderFrontRegardless() } } else { okno.orderOut(nil) }
        if zv, otkryt, !k.poteryan { if sek == nil { sek = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tikat() }; sek?.tolerance = 0.1 } } else { sek?.invalidate(); sek = nil }
        skvoz(mysh)
    }
    /// Обычный вид: беда, последняя реплика и — под мышью — кнопки. Кнопки ближе всего к Клодику: слова меняются, а они стоят на месте.
    private func strokoj(_ c: Kraski, svezho: Bool) -> Bool {
        let b = bedaZvonka, kn = raskryt ? knopki(c) : []; var s = "", cv = c.tekst, strok = 2, r = Mera.krupno
        if k.z.idet, svezho, let q = k.repliki.last(where: \.klod) { s = q.tekst }
        else if !k.delo.isEmpty { (s, r) = (k.delo, 20) } else if !k.beda.isEmpty { (s, cv, strok, r) = (k.beda, c.slovaBedy, 3, 20) }
        else if k.z.idet { if !k.poteryan, raskryt { if let q = k.repliki.last(where: \.klod) { s = q.tekst } else { (s, cv, r) = (slovBeda ?? "", c.vtoroj, 20) } } }
        else if raskryt || svezho && slovaVidno { if k.otvet.isEmpty { (s, cv, r) = (k.zvonki ? "Нажми — созвонимся. Файл брось сюда." : "Брось сюда файл — скопирую для чата.", c.vtoroj, 20) } else { s = k.otvet } }
        s = s.replacingOccurrences(of: "\n", with: " "); guard b != nil || !s.isEmpty || !kn.isEmpty else { return false }
        var pw: CGFloat = 0, sh = CGSize.zero; if let b { stavPlashku(b, c); pw = plashka.svoyaShirina - 8 }
        if !s.isEmpty { y = 0; w = Mera.slova + 2 * Mera.pole; polozhi(glavnoe, vlezet(s, r, strok), r, cv, .medium, strok: strok); sh = glavnoe.frame.size; let odna = ceil(glavnoe.attributedStringValue.size().width) + 6; if odna < sh.width { sh.width = odna } }
        // Беда и слова — друг под другом, по одному левому краю
        let krai: CGFloat = 7, kw = kn.isEmpty ? 0 : CGFloat(kn.count) * Mera.shag, telo = max(pw, sh.width), sl = sleva, pole = s.isEmpty ? krai : Mera.pole, vys = (b == nil ? 0 : 34) + sh.height + (b != nil && !s.isEmpty ? 6 : 0)
        y = max(Mera.vysota, vys + (s.isEmpty ? 14 : 18)); w = telo == 0 ? kw + 2 * krai : telo + 2 * pole + (kn.isEmpty ? 0 : kw + krai - (s.isEmpty ? 0 : 8))
        let x = telo == 0 || kn.isEmpty || sl ? pole : krai + kw + (s.isEmpty ? krai : pole - 8), verh = ((y - vys) / 2).rounded()
        if b != nil { plashka.frame = NSRect(x: x, y: verh, width: pw, height: 34) }; if !s.isEmpty { glavnoe.frame = NSRect(x: x - 2, y: verh + (b == nil ? 0 : 40), width: sh.width, height: sh.height) }
        for (i, q) in kn.enumerated() { q.isHidden = false; q.frame = NSRect(x: (sl ? w - krai - kw : krai) + CGFloat(i) * Mera.shag, y: ((y - 38) / 2).rounded(), width: Mera.shag, height: 38) }
        return true
    }
    /// Сколько фраз входит в две строки — целиком. Не вошла и первая — обрываем по слову, а не посреди него.
    private func vlezet(_ s: String, _ r: CGFloat, _ strok: Int) -> String {
        let f = Shrift.nash(r, .medium), odna = ("Ау" as NSString).size(withAttributes: [.font: f]).height; func est(_ x: String) -> Bool { (x as NSString).boundingRect(with: NSSize(width: Mera.slova - 6, height: 4000), options: .usesLineFragmentOrigin, attributes: [.font: f]).height < odna * (CGFloat(strok) + 0.5) }
        if s.count <= 400, est(s) { return s }; let nachalo = s.prefix(400); var fraza = "", slova = ""
        for i in nachalo.indices where nachalo[i] == " " { let x = String(nachalo[..<i]); guard est(x + "…") else { break }; slova = x + "…"; if let l = x.last, ".!?…".contains(l) { fraza = x } }
        return !fraza.isEmpty ? fraza : slova.isEmpty ? s : slova
    }
    /// Последние реплики, не больше четырёх и сколько входит целиком: без прокрутки, все по левому краю; его слова — тише цветом.
    private func istoriya(_ l: [Replika], _ c: Kraski) {
        var n = min(4, l.count); let shir = w - 2 * Mera.pole, mesta = Mera.chat - y - 56
        while true {
            let s = NSMutableAttributedString(); for (i, x) in l.suffix(n).enumerated() { let p = NSMutableParagraphStyle(); p.lineSpacing = 3; p.paragraphSpacingBefore = i == 0 ? 0 : 12; s.append(NSAttributedString(string: (i == 0 ? "" : "\n") + x.tekst.replacingOccurrences(of: "\n", with: " "), attributes: [.font: Shrift.nash(Mera.krupno, x.klod ? .medium : .regular), .foregroundColor: x.klod ? c.tekst : c.vtoroj, .paragraphStyle: p])) }
            glavnoe.maximumNumberOfLines = 0; glavnoe.attributedStringValue = s; let h = glavnoe.sizeThatFits(NSSize(width: shir, height: 4000)).height.rounded(.up)
            if h > mesta, n > 1 { n -= 1; continue }
            if h > mesta { polozhi(glavnoe, l.last!.tekst, Mera.krupno, c.tekst, .medium, strok: Int(mesta / (Mera.krupno * 1.35))) } else { glavnoe.isHidden = false; glavnoe.frame = NSRect(x: Mera.pole - 2, y: y, width: shir + 4, height: h); y += h + 8 }
            return
        }
    }
    /// Открытый чат и файл: то же поле, только выше.
    private func bolshoj(_ c: Kraski) -> Bool {
        let zv = k.z.idet; w = Mera.shiroko; y = 15
        var fajl = "", fajlSlova = "", neVstal = false, zhmi = false; switch k.fajl { case .net: break; case .stavlyu(let i): (fajl, fajlSlova) = (i, "Кладу в чат…"); case .vstal(let i): (fajl, fajlSlova) = (i, "Встал в поле чата. Проверь и отправь."); case .skopirovan(let i): (fajl, fajlSlova, zhmi) = (i, "Щёлкни в поле чата и нажми ⌘V", true); case .ne(let i, let p): (fajl, fajlSlova, neVstal) = (i, p + " Файл цел.", true) }
        let l = k.repliki.isEmpty ? (k.otvet.isEmpty ? [] : [Replika(id: "o", klod: true, t: 0, tekst: k.otvet)]) : k.repliki
        if otkryt {
            var x = Mera.pole, pr = w - 12; func sprava(_ b: Kn) { let bw = b.svoyaShirina; pr -= bw; b.frame = NSRect(x: pr, y: y - 1, width: bw, height: 30); b.isHidden = false; pr -= 4 }
            if zv { vremya.isHidden = false; vremya.font = Shrift.nash(18, .semibold); vremya.textColor = c.vtoroj; tikat(); let vw = vremya.sizeThatFits(NSSize(width: 200, height: 30)).width + 4; vremya.frame = NSRect(x: x - 2, y: y + 2, width: vw, height: 24); x += vw + 10 }
            krest.stav(.slova, "xmark", "", cvet: c.vtoroj, vsluh: "Свернуть чат"); sprava(krest); shest.stav(.slova, "gearshape.fill", "", cvet: c.vtoroj, vsluh: "Настройки"); sprava(shest)
            slysh.isHidden = false; slysh.stringValue = !k.delo.isEmpty ? k.delo : k.kudaImya.isEmpty ? "Чат" : k.kudaImya; slysh.font = Shrift.nash(18, .semibold); slysh.textColor = c.vtoroj; slysh.frame = NSRect(x: x - 2, y: y + 2, width: max(40, pr - x), height: 24); y += 38
        }
        if let b = bedaZvonka { stavPlashku(b, c); plashka.frame = NSRect(x: Mera.pole, y: y, width: plashka.svoyaShirina - 8, height: 34); y += 44 }
        if otkryt, !k.beda.isEmpty { polozhi(melko, k.beda, 20, c.slovaBedy, strok: 3) }
        if nadBroskom { polozhi(glavnoe, "Отпусти — возьму", 24, c.tekst, .semibold, strok: 1) }
        else if !fajl.isEmpty {
            let imya = k.kudaImya; polozhi(melko, neVstal ? "Не встал в чат" : zhmi ? "Скопировано" + (imya.isEmpty ? "" : " — для чата «\(imya)»") : imya.isEmpty ? "В чат" : "В чат «\(imya)»", 18, neVstal ? c.slovaBedy : c.vtoroj, .semibold, strok: 1, posle: 6); polozhi(kartochka, "📄 " + fajl, 20, c.tekst, .semibold, strok: 1, posle: 6); kartochka.lineBreakMode = .byTruncatingMiddle; polozhi(glavnoe, fajlSlova, zhmi ? 24 : 20, c.tekst, zhmi ? .semibold : .regular, strok: 3, posle: 10)
            if neVstal { vstavit.stav(.pilyulya, "", "Вставить", fon: Kraski.c(0xB4522F), cvet: .white); ubrat.stav(.pilyulya, "", "Убрать", fon: c.podlozhka, cvet: c.tekst); var x = Mera.pole; for b in [vstavit, ubrat] { b.isHidden = false; b.frame = NSRect(x: x, y: y, width: b.svoyaShirina, height: 40); x += b.svoyaShirina + 10 }; y += 50 }
            if zhmi { ubrat.stav(.pilyulya, "", "Готово", fon: c.podlozhka, cvet: c.tekst); ubrat.isHidden = false; ubrat.frame = NSRect(x: Mera.pole, y: y, width: ubrat.svoyaShirina, height: 40); y += 50 }
        }
        else if l.isEmpty { polozhi(glavnoe, slovBeda ?? "Здесь будут слова разговора.", 20, c.vtoroj, strok: 3) } else { istoriya(l, c) }
        if otkryt { let kn = knopki(c), x0 = sleva ? w - 7 - CGFloat(kn.count) * Mera.shag : 7; for (i, b) in kn.enumerated() { b.isHidden = false; b.frame = NSRect(x: x0 + CGFloat(i) * Mera.shag, y: y, width: Mera.shag, height: 38) }; y += 44 } else { y += 6 }
        return true
    }
    private var slovBeda: String? { if case .beda(let p) = k.slova { return p }; return nil }
    func vstan(u: NSRect, na: NSRect) { let sr = self.na != na || self.u.size != u.size; self.u = u; self.na = na; mesto(); if sr || okno.isVisible && sleva != stoitSleva { risuj() } }
    /// Блок — справа от Клодика, у правого края экрана — слева. Низ у обоих на одной линии. Сторона не зависит от длины слов: блок не прыгает.
    private var sleva: Bool { na.width > 0 && sleva(u) }
    private func sleva(_ u: NSRect) -> Bool { u.maxX + sprava + Mera.zazor + Mera.storona > na.maxX && u.minX - na.minX > na.maxX - u.maxX }
    private func rasstav(_ u: NSRect) -> NSPoint {
        let o = okno.frame.size, x = sleva(u) ? u.minX - Mera.zazor - o.width : u.maxX + sprava + Mera.zazor
        return NSPoint(x: min(max(x, na.minX + 4), na.maxX - o.width - 4), y: max(na.minY, min(u.minY, na.maxY - o.height - 4)))
    }
    private func mesto() { guard na.width > 0 else { return }; let m = rasstav(u); okno.setFrameOrigin(m); let y = m.y + okno.frame.height - u.midY; if tucha.hvostY != y { tucha.hvostY = y; tucha.forma() } }

    // MARK: мышь
    var lovit: String { lovitOblako ? "oblako" : "" }
    func ramki(u: NSRect) -> [NSRect] { na.width > 0 && okno.isVisible ? [NSRect(origin: rasstav(u), size: okno.frame.size)] : [] }
    private func nad(_ v: NSView, _ p: NSPoint, _ z: CGFloat) -> Bool { guard let o = v.window, o.isVisible else { return false }; return v.subviews.contains { b in b is Kn && b !== plashka && !b.isHidden && o.convertToScreen(b.convert(b.bounds, to: nil)).insetBy(dx: -z, dy: -z).contains(p) } }
    func nadKnopkoj(_ p: NSPoint, _ zapas: CGFloat) -> Bool { nad(tucha, p, zapas) || raskryt && okno.isVisible && okno.frame.contains(p) }
    /// Кнопки раскрывает мышь на самом Клодике, на звонке — и на словах: без звонка он от слов уступает дорогу. Раскрытый блок и чат ловят мышь, остальное пропускает её насквозь. Кнопку мыши держат — не меняем, иначе оборвётся начатое.
    func skvoz(_ p: NSPoint) {
        mysh = p; escSverit(); if !NEVIDIMO, NSEvent.pressedMouseButtons != 0, lovitOblako { return }
        let r = !skryt && !otkryt && (u.insetBy(dx: -4, dy: -4).contains(p) || (raskryt || k.z.idet) && okno.isVisible && okno.frame.insetBy(dx: -10, dy: -10).contains(p)); if r != raskryt { raskryt = r; return risuj() }
        lovitOblako = okno.isVisible && (otkryt || raskryt && okno.frame.contains(p) || nad(tucha, p, 0)); if !NEVIDIMO { okno.ignoresMouseEvents = !lovitOblako }
    }
}
