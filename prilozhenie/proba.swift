// Только проверка (KLODIK_PROBA=1): нажатия внутри своих окон и снимки своих окон. В обычной работе выключено.
import AppKit

extension Klodik {
    func proba(_ x: String) -> String? {
        let c = x.split(separator: " ").map(String.init); guard let k = c.first else { return nil }
        func mysh(_ t: NSEvent.EventType, _ w: NSWindow, _ p: NSPoint) { if let e = NSEvent.mouseEvent(with: t, location: w.convertPoint(fromScreen: p), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { w.sendEvent(e) } }
        let sr = NSPoint(x: naEkrane.midX, y: naEkrane.midY)
        switch k {
        case "klik": mysh(.leftMouseDown, okno, sr); mysh(.leftMouseUp, okno, sr)
        case "tashi": let dx = Double(c[1])!, dy = Double(c[2])!; mysh(.leftMouseDown, okno, sr); for i in 1...10 { mysh(.leftMouseDragged, okno, NSPoint(x: sr.x + dx * Double(i) / 10, y: sr.y + dy * Double(i) / 10)) }; mysh(.leftMouseUp, okno, NSPoint(x: sr.x + dx, y: sr.y + dy))
        case "navel": navel(c[1] == "1")
        case "esc": escNazhat()
        case "bros": let b = NSPasteboard(name: .init("klodik.proba.\(getpid())")); b.clearContents(); b.writeObjects([URL(fileURLWithPath: String(x.dropFirst(5))) as NSURL]); pojmal(b); return "\(Brosok.goditsya(b))"   // как будто бросили на Клодика
        case "bros_png": let b = NSPasteboard(name: .init("klodik.proba.\(getpid())")); b.clearContents(); b.setData(try! Data(contentsOf: URL(fileURLWithPath: String(x.dropFirst(9)))), forType: .png); pojmal(b)
        case "oblako": (kv as! Oblako).tucha.shchelk?()
        case "podmysh": let o = kv as! Oblako; guard let b = c.count > 1 ? ["mik": o.mik, "golos": o.golos, "trubka": o.trubka, "pozvonit": o.pozvonit][c[1]] : nil else { PodMyshju.uberi(); return "ок" }; PodMyshju.nad(b, cherez: 0) { b.podpis }   // как будто мышь постояла на кнопке; без имени — ушла
        case "podpis": return PodMyshju.p.okno.isVisible ? PodMyshju.p.t.stringValue : ""
        case "shrift": func polya(_ v: NSView) -> [NSTextField] { (v as? NSTextField).map { [$0] } ?? v.subviews.flatMap(polya) }; return "\(Shrift.est) " + Set(([okno, pult.okno, podskazka.okno, oblachko.okno, PodMyshju.p.okno] + kv.okna).compactMap(\.contentView).flatMap(polya).filter { !$0.stringValue.isEmpty }.compactMap { $0.font?.fontName }).sorted().joined(separator: " ")
        case "ramki": let o = ([okno, pult.okno, podskazka.okno, oblachko.okno] + kv.okna).enumerated().filter { $0.1.isVisible }.map { ("\($0.0)", [$0.1.frame.minX, $0.1.frame.minY, $0.1.frame.width, $0.1.frame.height].map(Double.init)) }; return String(decoding: try! JSONSerialization.data(withJSONObject: Dictionary(uniqueKeysWithValues: o)), as: UTF8.self)
        case "tema": NSApp.appearance = NSAppearance(named: c[1] == "0" ? .aqua : .darkAqua); kv.risuj()
        case "kursor": doroga.kursor = NSPoint(x: Double(c[1])!, y: Double(c[2])!); doroga.sverit()   // как будто мышь здесь; настоящую не читаем
        case "nadpisi": return (kv as! Oblako).okna.filter(\.isVisible).flatMap { $0.contentView!.subviews.filter { !$0.isHidden } }.compactMap { ($0 as? NSTextField)?.stringValue ?? ($0 as? Kn).map { "[\($0.slovo.isEmpty ? $0.accessibilityLabel() ?? "" : $0.slovo)\($0.isEnabled ? "" : "|серая")]" } }.joined(separator: " ")
        case "gde": let o = kv as! Oblako; guard let b = ["mik": o.mik, "pozvonit": o.pozvonit, "trubka": o.trubka, "vstavit": o.vstavit][c[1]], !b.isHidden, let w = b.window else { return "не видно" }; let r = w.convertToScreen(b.convert(b.bounds, to: nil)); return "\(Int(r.midX)) \(Int(r.midY))"
        case "nad": nadBroskom = c[1] == "1"
        case "replika": let r = kanal.repliki[Int(c[1])!]; return (r.klod ? "klod " : "ya ") + r.tekst
        case "otvet_vidno": return (kv as! Oblako).okno.isVisible ? "\(Int((kv as! Oblako).okno.frame.width))" : "0"
        case "knopka_k": let o = kv as! Oblako; guard let b = ["mik": o.mik, "golos": o.golos, "trubka": o.trubka, "pozvonit": o.pozvonit, "krest": o.krest, "shest": o.shest, "vstavit": o.vstavit, "ubrat": o.ubrat, "zakryt": o.zakryt][c[1]], !b.isHidden, b.window?.isVisible == true else { return "не видно" }; guard b.isEnabled else { return "выключена" }; b.nazhali()
        case "steklo":   // снимок стекла без окна на экране: под облачко подложена картинка, окно спрятано под обоями; → номер окна
            let o = kv as! Oblako, v = NSImageView(frame: o.tucha.bounds); v.image = NSImage(contentsOfFile: c[1]); v.imageScaling = .scaleAxesIndependently; o.tucha.subviews.first { $0 is NSImageView }?.removeFromSuperview(); o.tucha.addSubview(v, positioned: .below, relativeTo: o.tucha.steklo); o.tucha.steklo.blendingMode = .withinWindow; o.okno.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) - 5); o.okno.alphaValue = 1; return "\(o.okno.windowNumber)"
        case "zazhal": mysh(.leftMouseDown, okno, sr); mysh(.leftMouseDragged, okno, NSPoint(x: sr.x + 60, y: sr.y + 60)); return "\(tashat)"
        case "yarkost", "monitor": if k == "monitor" { ekrany = [] }; NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil); return "\(tashat)"
        case "vzglyad": let q = x.dropFirst(8).split(separator: "|", omittingEmptySubsequences: false).map(String.init); let v = Vzglyad(stadiya: Stadiya(rawValue: q[0]), klyuch: String(q[1].prefix(24)), tekst: q[1], svezh: true, chat: true); zanyat = true; s.razgovor = true; vzglyad = v; rech.uvidel(v); lico()   // как будто увидел в окне Duet
        case "razmer": pult.razmer.bar.doubleValue = Double(c[1])!; pult.razmer.bar.sendAction(pult.razmer.bar.action, to: pult.razmer.bar.target)   // как рукой: 0 — самый маленький, 1 — самый большой
        case "zvuk": pult.zvukProby = Double(c[1])!; pult.risuj()   // только картинка, громкость Мака не меняется
        case "tekst": probaTekst = String(x.dropFirst(6))   // Мак заперт — окна Duet не прочитать
        case "chto": return rech.tekst + " | \(f.vid.rawValue) \(rech.osnovanie)"
        case "pravaya": mysh(.rightMouseDown, okno, sr); mysh(.rightMouseUp, okno, sr)
        case "knopka": let b = ["govorit": pult.govorit, "slushat": pult.slushat, "golosom": pult.golosom, "tekstom": pult.tekstom, "klod": pult.klod, "krest": pult.krest, "ugol": pult.ugol, "tiho": pult.spokojno, "vid": pult.vid, "slova": pult.slova, "tishina": pult.tishina, "okraska": pult.okraska, "zvuk": pult.zvukStroka, "golos": pult.golosStroka, "klyuch": pult.klyuch, "ubrat": pult.klyuchUbrat, "prochitat": pult.prochitat][c[1]]; guard let b, !b.isHidden else { return "не видно" }; guard b.isEnabled else { return "выключена" }; b.nazhali()
        case "bukvy": pult.bukvy.bar.doubleValue = Double(c[1])!; pult.bukvy.bar.sendAction(pult.bukvy.bar.action, to: pult.bukvy.bar.target)
        case "scenka": probaScenka = c.count > 1 ? Scenka(rawValue: c[1]) : nil; scenka()
        case "vid": ot5 = c[1]; if let v = Vid(rawValue: c[1]) { f.lico(v); ot5Kogda = .infinity; ot5Smena = c[1] == "spit" ? -1000 : CACurrentMediaTime() }
        case "podlog": var n = s; for q in c.dropFirst() { let d = q.split(separator: "=").map(String.init), v = d[1] == "1"; switch d[0] { case "razgovor": n.razgovor = v; case "mik": n.mikDuet = v; case "golos": n.golos = v; case "dostup": n.dostup = v; case "znaem": n.znaem = v; case "okno": n.okno = v; case "neyasno": n.mikDuet = v ? nil : true; n.mikMaka = v ? true : n.mikMaka; n.slyshitClaude = false; case "mikser": pult.mikserEst = v; default: break } }; zanyat = true; s = n; f.mikrofon(s.znachok, m); lico(); pult.s = v; pult.risuj()
        case "ushel": NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didActivateApplicationNotification, object: nil)   // как будто впереди другая программа
        case "otpusti": zanyat = false; tik()
        case "ryad": let r = pult.spisok.documentView!.subviews.filter { !$0.isHidden }.compactMap { $0 as? Knopka }.sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }; guard c.count > 1 else { return r.map { "\($0.glavnoe)/\($0.znak)\($0.isEnabled ? "" : "-")" }.joined(separator: " ") }; let b = r[Int(c[1])!]; guard b.isEnabled else { return "выключена" }; b.nazhali()
        case "vidno": return pult.okno.contentView!.subviews.filter { !$0.isHidden }.map { ($0 as? Knopka).map { b in "[\(b.glavnoe)|\(b.melko)\(b.isEnabled ? "" : "|серая")]" } ?? ($0 as? NSTextField).map { "«\($0.stringValue)»" } ?? ($0 as? Polzunok).map { "{\($0.imya.stringValue)}" } ?? "список" }.joined(separator: " ")
        case "kadr": return ([okno, pult.okno, podskazka.okno, oblachko.okno] + kv.okna + [PodMyshju.p.okno]).enumerated().compactMap { i, w in w.isVisible ? snimok(w, "\(c[1])-\(i).png") : nil }.joined(separator: " ")
        default: return nil
        }
        return "ок"
    }
    /// Рисует сам, по слоям в эту самую минуту: разрешений не нужно, работает и при погашенном экране.
    func snimok(_ w: NSWindow, _ put: String) -> String {
        guard let v = w.contentView else { return "нет" }; let r = v.bounds.size, m: CGFloat = 3
        guard let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(r.width * m), pixelsHigh: Int(r.height * m), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return "нет" }
        b.size = r
        if w === okno, let g = NSGraphicsContext(bitmapImageRep: b)?.cgContext { g.scaleBy(x: self.m, y: self.m); (f.koren.presentation() ?? f.koren).render(in: g) } else { v.cacheDisplay(in: v.bounds, to: b) }
        try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: put)); return "\(b.pixelsWide)x\(b.pixelsHigh)"
    }
}
