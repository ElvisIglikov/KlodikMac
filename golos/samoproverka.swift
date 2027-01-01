#if PROBA
// Только пробная сборка: окно (не показывая), отдельная подставная запись в связке, настоящий вывод звука на нулевой громкости.
import AppKit

func samoproverka(_ chto: String) throws {
    switch chto {
    case "okno":
        Okno.prigotov(); let (a, f) = Okno.sdelaj("Ключ ElevenLabs не подошёл. Введи его заново."); f.stringValue = "abcdefghijklmnopqrstuvwxyz"; a.layout()
        let v = a.window.contentView!; if let b = v.bitmapImageRepForCachingDisplay(in: v.bounds) { v.cacheDisplay(in: v.bounds, to: b); try b.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: Papka.fajl("okno.png"))) }
        json(["zashchishcheno": f.cell is NSSecureTextFieldCell, "esc": a.buttons[1].keyEquivalent == "\u{1b}", "enter": a.buttons[0].keyEquivalent == "\r", "vstavka": NSApp.mainMenu?.items.first?.submenu?.items.first?.action == #selector(NSText.paste(_:)), "vidno": a.window.isVisible])
    case "svyazka":
        let s = Svyazka(sluzhba: "Klodik.proba.\(getpid())"), k = "podstavnoj-" + UUID().uuidString; defer { try? s.ubrat() }
        let do_ = s.est(); try s.zapishi(k); let raz = try s.chitaj() == k, est = s.est(); try s.zapishi(k + "2"); let dva = try s.chitaj() == k + "2"; try s.ubrat()
        json(["do": do_, "est": est, "raz": raz, "dva": dva, "posle": s.est()])
    case "zvuk":
        var r = [String: Any](); for sk in [1.0, 1.25] { let p = try Proigr(skorost: sk, gromkost: 0), t = Date(); try p.dobav((0..<24_000).map { sin(Float($0) * 0.1) * 0.1 }); try p.dozhdis(); r["\(sk)"] = Date().timeIntervalSince(t); p.stop() }; json(r)
    default: throw Beda(.vvod)
    }
}
#endif
