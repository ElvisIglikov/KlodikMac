// Пульт рядом с Клодиком: крупные кнопки. Каждая показывает то, что есть на самом деле, и меняется только вслед за настоящей переменой.
// Всё звуковое — под строкой «Звук»; что сейчас не сработает, не прячется, а бледнеет с причиной.
import AppKit

final class Knopka: NSButton {
    enum Cvet { case obychnyj, zelenyj, krasnyj, vybran }
    var cvet = Cvet.obychnyj { didSet { if cvet != oldValue { needsDisplay = true } } }
    var znak = "", glavnoe = "", melko = "", podpis = "", delo: (() -> Void)?, nad = false, yarko = false   // yarko — выбрано, нажимать незачем, но не серое
    var sprava = "" { didSet { if sprava != oldValue { needsDisplay = true } } }   // мелко у правого края
    override init(frame: NSRect) { super.init(frame: frame); isBordered = false; title = ""; target = self; action = #selector(nazhali); focusRingType = .none; addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)) }
    required init?(coder: NSCoder) { nil }
    @objc func nazhali() { PodMyshju.uberi(); delo?() }
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
    override func mouseEntered(with _: NSEvent) { nad = true; PodMyshju.nad(self) { [weak self] in self?.podpis ?? "" }; needsDisplay = true }
    override func mouseExited(with _: NSEvent) { nad = false; PodMyshju.uberi(self); needsDisplay = true }
    func stav(_ z: String, _ g: String, _ m: String = "", _ c: Cvet = .obychnyj, mozhno: Bool = true) {
        guard z != znak || g != glavnoe || m != melko || c != cvet || mozhno != isEnabled else { return }
        znak = z; glavnoe = g; melko = m; cvet = c; isEnabled = mozhno; setAccessibilityLabel(m.isEmpty ? g : g + ". " + m); needsDisplay = true
    }
    override func draw(_: NSRect) {
        let fon: NSColor = switch cvet { case .obychnyj: NSColor(white: 1, alpha: 0.10); case .zelenyj: NSColor(srgbRed: 0.13, green: 0.55, blue: 0.29, alpha: 1); case .krasnyj: NSColor(srgbRed: 0.78, green: 0.17, blue: 0.16, alpha: 1); case .vybran: NSColor(srgbRed: 0.36, green: 0.41, blue: 0.86, alpha: 1) }
        let p = NSBezierPath(roundedRect: bounds, xRadius: 9, yRadius: 9); fon.setFill(); p.fill()
        if isHighlighted { NSColor(white: 0, alpha: 0.25).setFill(); p.fill() } else if nad, isEnabled { NSColor(white: 1, alpha: 0.10).setFill(); p.fill() }
        let b = NSColor(white: 1, alpha: isEnabled || yarko ? 1 : 0.38), vys = bounds.height, krupno = vys > 50, r: CGFloat = krupno ? 16 : 13.5
        var x: CGFloat = glavnoe.isEmpty ? 0 : 11
        if let i = NSImage(systemSymbolName: znak, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: krupno ? 20 : 14, weight: .semibold).applying(.init(paletteColors: [b]))) {
            let mesto: CGFloat = glavnoe.isEmpty ? bounds.width - 2 * x : krupno ? 28 : 19; i.draw(in: NSRect(x: x + (mesto - i.size.width) / 2, y: (vys - i.size.height) / 2, width: i.size.width, height: i.size.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil); x += mesto + 7
        }
        let st = NSMutableParagraphStyle(); st.lineBreakMode = .byTruncatingTail
        let g = NSAttributedString(string: glavnoe, attributes: [.font: Shrift.nash(r, .semibold), .foregroundColor: b, .paragraphStyle: st]), w = bounds.width - x - 7
        let mw = (melko as NSString).size(withAttributes: [.font: Shrift.nash(11.5)]).width, mr = mw > w ? max(10, 11.5 * w / (mw + 1)) : 11.5   // причина чуть длиннее половинной кнопки — мельче, но целиком
        let m = NSAttributedString(string: melko, attributes: [.font: Shrift.nash(mr), .foregroundColor: b.withAlphaComponent(isEnabled || yarko ? 0.82 : 0.6), .paragraphStyle: st])
        let hg = g.size().height, hm = melko.isEmpty ? 0 : m.size().height, y0 = (vys - hg - hm) / 2
        let q = NSAttributedString(string: sprava, attributes: [.font: Shrift.nash(12), .foregroundColor: b.withAlphaComponent(isEnabled || yarko ? 0.7 : 0.6)]), qw = sprava.isEmpty ? 0 : q.size().width + 8; if qw > 0 { q.draw(at: NSPoint(x: bounds.width - qw - 3, y: (vys - q.size().height) / 2)) }
        g.draw(in: NSRect(x: x, y: y0, width: w - qw, height: hg)); if hm > 0 { m.draw(in: NSRect(x: x, y: y0 + hg, width: w, height: hm)) }
    }
    override var isFlipped: Bool { true }
}

final class Panel: NSPanel {
    init(_ r: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: r), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = true; hidesOnDeactivate = false; animationBehavior = .none; becomesKeyOnlyIfNeeded = true; isReleasedWhenClosed = false
        level = NSWindow.Level(NSWindow.Level.screenSaver.rawValue + 2); collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]; appearance = NSAppearance(named: .darkAqua)
        let v = Fon(frame: NSRect(origin: .zero, size: r)); contentView = v
    }
    override var canBecomeKey: Bool { false }   // набор в другом окне не прерывается
    final class Fon: NSView {
        override var isFlipped: Bool { true }
        override func draw(_: NSRect) { let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 16, yRadius: 16); NSColor(white: 0.12, alpha: 0.97).setFill(); p.fill(); NSColor(white: 1, alpha: 0.16).setStroke(); p.stroke() }
    }
}

/// Подпись, ползунок и число: число видно сразу, пока двигаешь.
final class Polzunok: NSView {
    final class Bar: NSSlider { override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true } }
    let bar = Bar(), imya = NSTextField(labelWithString: ""), chislo = NSTextField(labelWithString: ""); var delo: ((Double) -> Void)?, pokaz: (Double) -> String = { "\(Int(($0 * 100).rounded())) %" }
    override var isFlipped: Bool { true }
    init(_ n: String) {
        super.init(frame: NSRect(x: 0, y: 0, width: Pult.K, height: 26)); imya.stringValue = n
        for (l, x, w, a) in [(imya, 2.0, 88.0, NSTextAlignment.left), (chislo, Double(Pult.K) - 42, 42.0, .right)] { l.font = Shrift.nash(12, .regular); l.textColor = NSColor(white: 1, alpha: 0.72); l.alignment = a; l.frame = NSRect(x: x, y: 5, width: w, height: 16); addSubview(l) }
        bar.minValue = 0; bar.maxValue = 1; bar.isContinuous = true; bar.target = self; bar.action = #selector(dvigayut); bar.frame = NSRect(x: 92, y: 2, width: Pult.K - 92 - 46, height: 22); bar.setAccessibilityLabel(n); addSubview(bar)
    }
    required init?(coder: NSCoder) { nil }
    @objc private func dvigayut() { chislo.stringValue = pokaz(bar.doubleValue); delo?(bar.doubleValue) }
    func stav(_ v: Double?) { bar.isEnabled = v != nil; imya.alphaValue = v == nil ? 0.5 : 1; if let v { if abs(bar.doubleValue - v) > 0.004 { bar.doubleValue = v }; chislo.stringValue = pokaz(v) } else { chislo.stringValue = "—" } }
}

/// Список голосов: «Родной» и голоса ElevenLabs. Нажал на имя — выбрал, на треугольник — послушал.
final class Spisok: NSScrollView {
    static let RYAD: CGFloat = 34
    final class List: NSView { override var isFlipped: Bool { true } }
    private let list = List(); private var bylo = [Golosa.Golos](), imena = [Knopka](), proby = [Knopka](); var nado = false
    init() {
        super.init(frame: .zero); drawsBackground = false; hasVerticalScroller = true; scrollerStyle = .overlay; autohidesScrollers = true; documentView = list; contentView.drawsBackground = false; verticalScrollElasticity = .none
    }
    required init?(coder: NSCoder) { nil }
    /// Высота: до пяти с половиной рядов — видно, что ниже есть ещё.
    func vysota(_ n: Int) -> CGFloat { min(CGFloat(n) * Spisok.RYAD, 5.5 * Spisok.RYAD) }
    func risuj(_ g: Golosa, vZvonke: Bool, mozhno: Bool) {
        if g.spisok != bylo || imena.isEmpty {
            bylo = g.spisok; (imena + proby).forEach { $0.removeFromSuperview() }; imena = []; proby = []
            for i in 0...bylo.count {
                let b = Knopka(); b.delo = { [weak g] in guard let g else { return }; i == 0 ? g.rodnoj() : g.vybrat(g.spisok[i - 1].id) }; list.addSubview(b); imena.append(b)
                guard i > 0 else { continue }; let p = Knopka(); p.delo = { [weak g] in g?.proba(g?.spisok[i - 1].id ?? "") }; list.addSubview(p); proby.append(p)
            }
            nado = true
        }
        scrollerStyle = .overlay; let w = Pult.K; list.frame = NSRect(x: 0, y: 0, width: w, height: CGFloat(imena.count) * Spisok.RYAD)
        if nado { nado = false; let i = bylo.firstIndex { $0.id == g.vybran?.id } ?? 0; frame.size.height = vysota(imena.count); contentView.scroll(to: NSPoint(x: 0, y: i < 4 ? 0 : min(CGFloat(i - 1) * Spisok.RYAD, list.frame.height - frame.height))); reflectScrolledClipView(contentView) }   // выбранный — на виду
        for (i, b) in imena.enumerated() {
            let x = i == 0 ? nil : bylo[i - 1], on = g.vybran?.id == x?.id, y = CGFloat(i) * Spisok.RYAD, igrat = i > 0 && !vZvonke
            b.stav(on ? "checkmark" : "person.wave.2", x?.imya ?? "Родной", "", on ? .vybran : .obychnyj, mozhno: mozhno && !on); b.yarko = on; b.sprava = x?.vid ?? "Клодик не читает"; b.frame = NSRect(x: 0, y: y, width: igrat ? w - 40 : w, height: 30)
            guard i > 0 else { continue }; let p = proby[i - 1], zv = g.probuyu == x!.id; p.isHidden = !igrat
            p.stav(zv ? "stop.fill" : "play.fill", "", "", zv ? .vybran : .obychnyj, mozhno: zv || (mozhno && !g.zvuchit)); p.setAccessibilityLabel(zv ? "Замолчать" : "Послушать: " + x!.imya); p.frame = NSRect(x: w - 34, y: y, width: 34, height: 30)
        }
    }
}

final class Pult {
    enum Razdel { case nichego, zvuk, golos, vid }   // golos — список голосов, он внутри «Звука»
    static let W: CGFloat = 276, K: CGFloat = 276 - 24
    let okno = Panel(NSSize(width: Pult.W, height: 300)), shapka = NSTextField(labelWithString: ""), zametka = NSTextField(wrappingLabelWithString: "")
    let krest = Knopka(), govorit = Knopka(), slushat = Knopka(), golosom = Knopka(), tekstom = Knopka(), klod = Knopka(), vid = Knopka(), spokojno = Knopka(), slova = Knopka(), ugol = Knopka(), tishina = Knopka(), okraska = Knopka(), zvukStroka = Knopka(), golosStroka = Knopka(), klyuch = Knopka(), klyuchUbrat = Knopka(), prochitat = Knopka(), spisok = Spisok(), poyasnenie = NSTextField(wrappingLabelWithString: ""), prichina = NSTextField(wrappingLabelWithString: "")
    let zvuk = Polzunok("Звук Мака"), gKlod = Polzunok("Клод"), gOst = Polzunok("Остальное"), prozr = Polzunok("Прозрачность"), razmer = Polzunok("Рост Клодика"), bukvy = Polzunok("Размер текста"); var bukvyDelo: ((Double) -> Void)?
    static let KR: CGFloat = 1.42   // весь пульт крупнее: самая мелкая надпись — 17
    var golosa: Golosa?, chitat: (() -> Void)?
    var zvukProby: Double?, tiho = false, slovaVidno = true, otkroj = Razdel.nichego, sistemnoTiho: () -> Bool = { false }, bezDvizheniya: (() -> Void)?, vUgol: (() -> Void)?, slovaVkl: (() -> Void)?
    var s = Sostoyanie(), zanyato = "", beda = "", mikserEst = false, gromkostKlod = 1.0, gromkostOst = 1.0, okras = "Обычный"
    var kanal: Kanal?, svoj: () -> Bool = { false }   // звонок Claude ведёт канал, а не Duet
    private var zv: Kanal? { svoj() ? kanal : nil }
    var otkryt: Bool { okno.isVisible }
    var vZvuke: Bool { otkroj == .zvuk || otkroj == .golos }
    /// Что нажали: дело и что сейчас написать, пока оно делается.
    var delai: ((String, @escaping () -> String?) -> Void)?, zakryt: (() -> Void)?, prozrachnost: ((Double) -> Void)?, rost: ((Double) -> Void)?, mikser: ((Double?, Double?) -> Void)?, okrasit: (() -> Void)?

    init() {
        let v = okno.contentView!
        zvuk.delo = { Gromkost.postav($0) }; gKlod.delo = { [weak self] in self?.mikser?($0, nil) }; gOst.delo = { [weak self] in self?.mikser?(nil, $0) }
        prozr.delo = { [weak self] in self?.prozrachnost?(1 - $0 * 0.8) }; razmer.delo = { [weak self] in self?.rost?($0) }; bukvy.pokaz = { "\(Int((18 + $0 * 16).rounded()))" }; bukvy.delo = { [weak self] in self?.bukvyDelo?($0) }
        shapka.font = Shrift.nash(12.5, .medium); shapka.textColor = NSColor(white: 1, alpha: 0.85); shapka.lineBreakMode = .byTruncatingTail; v.addSubview(shapka)
        zametka.font = Shrift.nash(12); zametka.textColor = NSColor(srgbRed: 1, green: 0.80, blue: 0.45, alpha: 1); v.addSubview(zametka)
        poyasnenie.font = Shrift.nash(12); poyasnenie.textColor = NSColor(white: 1, alpha: 0.72); v.addSubview(poyasnenie)
        prichina.font = Shrift.nash(12); prichina.textColor = NSColor(white: 1, alpha: 0.6); v.addSubview(prichina)
        ([krest, govorit, slushat, golosom, tekstom, klod, vid, spokojno, slova, ugol, tishina, okraska, zvukStroka, golosStroka, klyuch, klyuchUbrat, prochitat, spisok] as [NSView] + [zvuk, gKlod, gOst, prozr, razmer, bukvy]).forEach(v.addSubview)
        krest.stav("xmark", ""); krest.setAccessibilityLabel("Закрыть пульт"); krest.delo = { [weak self] in self?.zakryt?() }
        govorit.delo = { [weak self] in guard let self else { return }; let s = s; if let k = zv { return s.razgovor ? k.mikrofon() : k.pozvonit() }
            if !s.znaem { delai?("Открываю Duet…") { Delo.otkroj() } } else if !s.razgovor { delai?("Начинаю разговор…") { Delo.razgovor(true) } } else { delai?(s.mik == .vykl ? "Включаю микрофон…" : "Выключаю микрофон…") { Delo.mikrofon(s.mik == .vykl) } } }
        // Сначала закрыть микрофон, потом просить голос; повторное нажатие микрофон не открывает
        slushat.delo = { [weak self] in guard let self else { return }; let s = s; if let k = zv { if k.z.mik != false { k.mikrofon() }; return }; delai?("Выключаю микрофон…") { if let b = Delo.mikrofon(false) { return b }; return s.golos == false ? Delo.golos(true).map { "Микрофон выключен. " + $0 } : nil } }
        golosom.delo = { [weak self] in if let k = self?.zv { if k.z.golos == false { k.golos() }; return }; self?.delai?("Включаю голос…") { Delo.golos(true) } }; tekstom.delo = { [weak self] in if let k = self?.zv { if k.z.golos != false { k.golos() }; return }; self?.delai?("Выключаю голос…") { Delo.golos(false) } }
        klod.delo = { [weak self] in if let k = self?.zv { return k.polozhit() }; self?.delai?("Выключаю Клода…") { Delo.razgovor(false) } }
        vid.delo = { [weak self] in guard let self else { return }; otkroj = otkroj == .vid ? .nichego : .vid; risuj() }
        spokojno.delo = { [weak self] in self?.bezDvizheniya?() }; slova.delo = { [weak self] in self?.slovaVkl?() }; ugol.delo = { [weak self] in self?.vUgol?() }; okraska.delo = { [weak self] in self?.okrasit?() }
        zvukStroka.delo = { [weak self] in guard let self else { return }; otkroj = vZvuke ? .nichego : .zvuk; risuj() }
        golosStroka.delo = { [weak self] in guard let self else { return }; otkroj = otkroj == .golos ? .zvuk : .golos; if otkroj == .golos { golosa?.zagruzi() }; risuj() }
        klyuch.delo = { [weak self] in self?.golosa?.vvestiKlyuch() }; klyuchUbrat.delo = { [weak self] in self?.golosa?.ubratKlyuch() }; prochitat.delo = { [weak self] in self?.chitat?() }
        tishina.delo = { [weak self] in if let z = Gromkost.zaglushen() { Gromkost.zaglushi(!z) }; self?.risuj() }
        risuj()
    }
    /// Кнопки всегда на своих местах: что сейчас не сработает, бледное и с причиной.
    func risuj() {
        let kan = self.zv, zanyato = kan?.delo ?? self.zanyato, est = zanyato.isEmpty, zv = s.razgovor, tolko = zv && s.mik == .vykl && s.golos != false
        shapka.stringValue = !est ? zanyato : kan != nil ? "Настройки" : !s.znaem ? "Duet не отвечает" : zv ? "Разговор идёт" : "Разговора сейчас нет"
        if !s.znaem, kan == nil { govorit.stav("questionmark", "Открыть Duet", "не вижу, идёт ли разговор", mozhno: est) }
        else if !zv { govorit.stav(kan == nil ? "mic.fill" : "phone.fill", kan == nil ? "Говорить" : "Позвонить", kan == nil ? "начать разговор с Клодом" : "в чат", kan == nil ? .obychnyj : .zelenyj, mozhno: est) }
        else { switch s.mik {
            case .vkl: govorit.stav("mic.fill", "Микрофон включён", "нажми — выключу", .zelenyj, mozhno: est)
            case .vykl: govorit.stav("mic.slash.fill", "Микрофон выключен", "нажми — и говори", .krasnyj, mozhno: est)
            case .neyasno: govorit.stav("mic.fill", "Микрофон", mozhno: est)   // не знаем — не пишем: только подсказка под мышью
        } }; govorit.podpis = zv && s.znaem && s.mik == .neyasno ? "Нажми — выключу" : ""
        let net = !s.znaem ? (kan == nil ? "Duet молчит" : "нет связи") : !zv ? "нет разговора" : ""   // почему кнопки разговора сейчас не сработают
        slushat.stav("headphones", "Только слушать", "", tolko ? .vybran : .obychnyj, mozhno: est && net.isEmpty && !tolko); slushat.yarko = tolko; slushat.sprava = net
        let netG = !net.isEmpty ? net : kan != nil ? (s.golos == nil ? "пока нельзя" : "") : !s.dostup ? "в самом Duet" : s.golos == nil ? "Duet не даёт" : ""
        golosom.stav("speaker.wave.2.fill", "Голосом", netG, netG.isEmpty && s.golos == true ? .vybran : .obychnyj, mozhno: est && netG.isEmpty); tekstom.stav("text.bubble", "Текстом", netG, netG.isEmpty && s.golos == false ? .vybran : .obychnyj, mozhno: est && netG.isEmpty)
        let netK = !net.isEmpty ? net : kan != nil ? "" : !s.dostup ? "в самом Duet" : s.slyshitClaude ? "он не в Duet" : ""
        klod.stav(kan == nil ? "power" : "phone.down.fill", kan == nil ? "Выключить" : "Завершить", netK.isEmpty ? (kan == nil ? "Клода" : "звонок") : netK, mozhno: est && netK.isEmpty)
        let g = zvukProby ?? Gromkost.skolko(), z = zvukProby == nil ? Gromkost.zaglushen() : false, nem = z == true; zvuk.stav(g.map { nem ? 0 : $0 })
        tishina.stav(nem ? "speaker.slash.fill" : "speaker.fill", g == nil ? (nem ? "Вернуть звук Мака" : "Заглушить Мак") : "", "", nem ? .krasnyj : .obychnyj); tishina.setAccessibilityLabel(nem ? "Вернуть звук Мака" : "Заглушить Мак")
        gKlod.stav(mikserEst ? gromkostKlod : nil); gOst.stav(mikserEst ? gromkostOst : nil); okraska.stav("waveform", "Тембр: " + okras, mozhno: mikserEst)
        zvukStroka.stav(vZvuke ? "chevron.up" : "chevron.down", "Звук"); zvukStroka.sprava = nem ? "выключен" : g.map { "\(Int(($0 * 100).rounded())) %" } ?? ""
        vid.stav(otkroj == .vid ? "chevron.up" : "chevron.down", "Вид"); ugol.stav("arrow.down.left", "В угол")
        let netD = sistemnoTiho(); spokojno.stav("figure.walk", "Движение", netD ? "так в macOS" : "", tiho || netD ? .obychnyj : .vybran, mozhno: !netD); slova.stav("text.bubble", kan == nil ? "Слова" : "Слова", "", slovaVidno ? .vybran : .obychnyj)
        // Раскладка сверху вниз; закрытый раздел места не занимает
        var y: CGFloat = 40; let k = Pult.K, x0: CGFloat = 12, pol = (k - 8) / 2
        shapka.frame = NSRect(x: 16, y: 13, width: k - 40, height: 17); krest.frame = NSRect(x: Pult.W - 36, y: 9, width: 26, height: 26)
        func ryad(_ l: [(NSView, Bool)], _ h: CGFloat, zazor: CGFloat = 7) { l.forEach { $0.0.isHidden = !$0.1 }; let v = l.filter(\.1).map(\.0); guard !v.isEmpty else { return }; for (i, q) in v.enumerated() { q.frame = NSRect(x: x0 + CGFloat(i) * (pol + 8), y: y, width: v.count == 2 ? pol : k, height: h) }; y += h + zazor }
        let duet = kan == nil   // звонком правят кнопки у самого Клодика: здесь остались настройки, серых кнопок нет
        ryad([(govorit, duet)], 52); ryad([(slushat, duet)], 34); ryad([(golosom, duet), (tekstom, duet)], netG.isEmpty ? 34 : 42); ryad([(klod, duet)], 42, zazor: 9)
        let zvO = vZvuke; ryad([(zvukStroka, true)], 30)
        // Клавиша тишины стоит на месте подписи «Звук Мака»; у выхода её нет — подпись. Громкость с Мака не меняется — ползунок бледный, а тишина отдельной кнопкой
        ryad([(zvuk, zvO)], 26, zazor: 6); let ryadom = zvO && z != nil && g != nil
        if ryadom { tishina.isHidden = false; tishina.frame = NSRect(x: x0, y: zvuk.frame.minY, width: 26, height: 26) } else { ryad([(tishina, zvO && z != nil)], 30) }
        zvuk.imya.isHidden = ryadom; zvuk.bar.frame = ryadom ? NSRect(x: 34, y: 2, width: k - 80, height: 22) : NSRect(x: 92, y: 2, width: k - 138, height: 22)
        let mi = otkroj == .zvuk && (duet || mikserEst)   // открыт список голосов — ползунки уступают ему место
        ryad([(gKlod, mi)], 26, zazor: 0); ryad([(gOst, mi)], 26, zazor: 4); ryad([(okraska, mi)], 30)
        let pr = !duet ? "" : [g == nil ? "Громкость этого выхода меняется на нём самом." : "", mikserEst ? "" : "Клод, остальное и тембр отдельно — когда macOS разрешит «Запись системного звука». Окно покажет команда ./ustanovit.sh mikser."].filter { !$0.isEmpty }.joined(separator: "\n")
        prichina.stringValue = pr; prichina.isHidden = !mi || pr.isEmpty; if !prichina.isHidden { let h = prichina.sizeThatFits(NSSize(width: k - 8, height: 200)).height; prichina.frame = NSRect(x: 16, y: y, width: k - 8, height: h); y += h + 8 }
        /// Строка «Голос»: чем Клодик читает ответы. Звонок она не меняет, и это сказано прямо здесь.
        func golosRazdel() {
            guard let g = golosa, Golosa.est else { return ([golosStroka, klyuch, klyuchUbrat, prochitat, spisok, poyasnenie] as [NSView]).forEach { $0.isHidden = true } }
            let da = otkroj == .golos
            golosStroka.stav(da ? "chevron.up" : "chevron.down", "Голос: " + (g.vybran?.imya ?? "Родной")); ryad([(golosStroka, zvO)], 30)
            let netC = g.vybran == nil ? "сначала выбери голос" : s.razgovor ? "идёт разговор" : kan != nil ? (kan!.otvet.isEmpty ? "ответа пока не было" : "") : !s.dostup ? "ответ — в самом Duet" : !s.okno ? "открой окно Duet" : ""
            prochitat.stav(g.chitaet ? "stop.fill" : "play.fill", g.chitaet ? "Замолчать" : "Прочитать ответ", g.chitaet ? "" : netC, g.chitaet ? .vybran : .obychnyj, mozhno: g.chitaet || (netC.isEmpty && !g.zhdu && !g.zvuchit)); ryad([(prochitat, g.chitaet || zvO)], netC.isEmpty || g.chitaet ? 34 : 42)   // читает — «Замолчать» на виду и при закрытом «Звуке»
            poyasnenie.isHidden = !da
            if da {
                poyasnenie.stringValue = "Этим голосом Клодик читает ответы. В звонке голос остаётся родным." + (g.vybran == nil && g.klyuch && !g.pochemu.isEmpty && beda.isEmpty ? "\n" + g.pochemu : "")
                let h = poyasnenie.sizeThatFits(NSSize(width: k - 8, height: 200)).height; poyasnenie.frame = NSRect(x: 16, y: y, width: k - 8, height: h); y += h + 8
            }
            klyuch.stav("key.fill", "Указать свой ключ", "ElevenLabs, в окне macOS", .vybran, mozhno: !g.zhdu); ryad([(klyuch, da && !g.klyuch)], 42)
            let vidno = da && g.klyuch, pusto = g.spisok.isEmpty; if !vidno { spisok.isHidden = true }
            if vidno { spisok.nado = spisok.nado || spisok.isHidden; spisok.isHidden = false; spisok.risuj(g, vZvonke: s.razgovor, mozhno: !g.zhdu); let h = spisok.vysota(g.spisok.count + 1); spisok.frame = NSRect(x: 12, y: y, width: k, height: h); y += h + 5 }
            klyuchUbrat.stav(g.gruzhu ? "hourglass" : "key.slash", g.gruzhu && pusto ? "Загружаю голоса…" : "Убрать ключ", mozhno: !g.zhdu && !(g.gruzhu && pusto)); ryad([(klyuchUbrat, vidno)], 30)
        }
        golosRazdel()
        let v = otkroj == .vid; ryad([(vid, true)], 30); ryad([(prozr, v)], 26, zazor: 0); ryad([(razmer, v)], 26, zazor: 0); ryad([(bukvy, v)], 26, zazor: 4); ryad([(slova, v), (spokojno, v)], netD ? 42 : 32); ryad([(ugol, v)], 32)
        zametka.isHidden = beda.isEmpty; zametka.stringValue = beda; if !beda.isEmpty { let h = zametka.sizeThatFits(NSSize(width: k - 8, height: 200)).height; zametka.frame = NSRect(x: 16, y: y, width: k - 8, height: h); y += h + 7 }
        y += 5; let vy = (y * Pult.KR).rounded(); if okno.frame.height != vy { let f = okno.frame; okno.setFrame(NSRect(x: f.minX, y: f.maxY - vy, width: Pult.W * Pult.KR, height: vy), display: true); okno.contentView?.setBoundsSize(NSSize(width: Pult.W, height: y)); okno.contentView?.needsDisplay = true; postav?() }
    }
    var postav: (() -> Void)?
    /// Рядом с Клодиком, целиком на его экране: над ним или под ним, иначе сбоку.
    func vstan(u k: NSRect, na e: NSRect) {
        let r = okno.frame.size; var x = k.midX - r.width / 2, y = k.maxY + 10
        if y + r.height > e.maxY { y = k.minY - 10 - r.height }
        if y < e.minY { y = k.midY - r.height / 2; x = k.maxX + 10 + r.width <= e.maxX ? k.maxX + 10 : k.minX - 10 - r.width }
        okno.setFrameOrigin(NSPoint(x: min(max(x, e.minX + 8), e.maxX - r.width - 8), y: min(max(y, e.minY + 8), e.maxY - r.height - 8)))
    }
}

/// Подсказка при наведении: что на какой кнопке.
final class Podskazka {
    let okno = Panel(NSSize(width: 250, height: 64)), t = NSTextField(wrappingLabelWithString: "")
    init() { okno.ignoresMouseEvents = true; t.font = Shrift.nash(12.5); t.textColor = .white; okno.contentView!.addSubview(t) }
    func pokazhi(_ s: String, u k: NSRect, na e: NSRect) {
        t.stringValue = s; let r = t.sizeThatFits(NSSize(width: 280, height: 200)); t.frame = NSRect(x: 12, y: 9, width: r.width + 2, height: r.height)
        let w = r.width + 26, h = r.height + 18, y = k.maxY + 8 + h <= e.maxY ? k.maxY + 8 : k.minY - 8 - h
        okno.setFrame(NSRect(x: min(max(k.midX - w / 2, e.minX + 6), e.maxX - w - 6), y: y, width: w, height: h), display: true); okno.orderFrontRegardless()
    }
    func uberi() { okno.orderOut(nil) }
}

/// Подпись кнопки под мышью: своя вместо системной — та рисует только системным шрифтом. Кнопка пропала или прошло 4 с — уходит.
enum PodMyshju {
    static let p: Podskazka = { let p = Podskazka(); if NEVIDIMO { p.okno.alphaValue = 0; p.okno.hasShadow = false }; return p }()
    private static weak var kto: NSView?; private static var chasy: Timer?
    private static func vidna(_ v: NSView) -> Bool { !v.isHiddenOrHasHiddenAncestor && v.window?.isVisible == true }
    static func nad(_ v: NSView, cherez: Double = 0.7, _ slova: @escaping () -> String) {
        uberi(); guard !slova().isEmpty else { return }; kto = v
        chasy = Timer.scheduledTimer(withTimeInterval: cherez, repeats: false) { _ in
            guard let v = kto, vidna(v), let o = v.window, let e = o.screen ?? NSScreen.main, !slova().isEmpty else { return uberi() }
            p.pokazhi(slova(), u: o.convertToScreen(v.convert(v.bounds, to: nil)), na: e.visibleFrame); let konec = CACurrentMediaTime() + 4
            chasy = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in if CACurrentMediaTime() > konec || kto.map(vidna) != true { uberi() } }
        }
    }
    /// v — чья подпись: мышь уже на соседней кнопке — её подпись не трогаем.
    static func uberi(_ v: NSView? = nil) { if let v, let k = kto, v !== k { return }; chasy?.invalidate(); chasy = nil; kto = nil; if p.okno.isVisible { p.uberi() } }
}
