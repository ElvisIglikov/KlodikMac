// Один шрифт на всего Клодика — Nunito. Файлы — в самой программе: Resources/shrift; их нет — системный скруглённый.
// Этот же файл входит в golos (ссылка golos/shrift.swift): окно ключа пишет им же. Окна самой macOS (запрос доступа) шрифт не меняют.
import AppKit

enum Shrift {
    /// Знаки, которых в Nunito нет (редкие значки), — тоже скруглённые.
    private static func krugly(_ r: CGFloat, _ w: NSFont.Weight) -> NSFont { let s = NSFont.systemFont(ofSize: r, weight: w); return s.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: r) } ?? s }
    static let est: Bool = {
        guard let p = Bundle.main.resourceURL?.appendingPathComponent("shrift"), let l = try? FileManager.default.contentsOfDirectory(at: p, includingPropertiesForKeys: nil).filter({ $0.pathExtension == "ttf" }), !l.isEmpty else { return false }
        l.forEach { _ = CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil) }; return NSFont(name: "KlodikNunito-Bold", size: 12) != nil
    }()
    /// Толщины — как в показе, от 600: каждая на две ступени жирнее системной. Цифры у него и так одной ширины.
    static func nash(_ r: CGFloat, _ w: NSFont.Weight = .regular) -> NSFont {
        let i = w.rawValue >= NSFont.Weight.heavy.rawValue ? "Black" : w.rawValue >= NSFont.Weight.semibold.rawValue ? "ExtraBold" : w.rawValue >= NSFont.Weight.medium.rawValue ? "Bold" : "SemiBold", z = krugly(r, w)
        guard est, let f = NSFont(name: "KlodikNunito-" + i, size: r) else { return z }
        return NSFont(descriptor: f.fontDescriptor.addingAttributes([.cascadeList: [z.fontDescriptor]]), size: r) ?? f
    }
    /// Готовое окно macOS (NSAlert): те же размеры, наш шрифт.
    static func pereodet(_ v: NSView) {
        if let c = v as? NSControl, c is NSTextField || c is NSButton, let f = c.font { let zhir = NSFontManager.shared.weight(of: f) >= 8 || f.fontDescriptor.symbolicTraits.contains(.bold); let n = nash(f.pointSize, zhir ? .semibold : .regular); c.font = n
            if let t = c as? NSTextField, !t.isEditable, t.attributedStringValue.length > 0 { let m = NSMutableAttributedString(attributedString: t.attributedStringValue); m.addAttribute(.font, value: n, range: NSRange(location: 0, length: m.length)); t.attributedStringValue = m }   // слова в NSAlert несут свой шрифт
        }
        v.subviews.forEach(pereodet)
    }
}
