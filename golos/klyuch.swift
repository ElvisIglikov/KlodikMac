// Ключ владельца: вводит сам в защищённое поле, лежит только в связке ключей macOS под именем Klodik. Не печатается и в аргументы не попадает.
import AppKit
import Security

enum Klyuch {
    static let SCHET = "ElevenLabs"
    static func pohozh(_ k: String) -> Bool { (20...200).contains(k.utf8.count) && k.utf8.allSatisfy { (0x21...0x7e).contains($0) } }
    #if PROBA
    // Пробная сборка связку владельца не трогает: подставной ключ — файлом в папке теста. Настоящую связку проверяет отдельная запись, см. samoproverka.
    static func est() -> Bool { FileManager.default.fileExists(atPath: Papka.fajl("klyuch")) }
    static func chitaj() throws -> String { guard let d = FileManager.default.contents(atPath: Papka.fajl("klyuch")) else { throw Beda(.net_klyucha) }; return String(decoding: d, as: UTF8.self) }
    static func zapishi(_ k: String) throws { try Papka.sozdaj(); try Papka.zapishi("klyuch", Data(k.utf8)) }
    static func ubrat() throws { unlink(Papka.fajl("klyuch")) }
    #else
    static let svyazka = Svyazka(sluzhba: "Klodik")
    static func est() -> Bool { svyazka.est() }
    static func chitaj() throws -> String { try svyazka.chitaj() }
    static func zapishi(_ k: String) throws { try svyazka.zapishi(k) }
    static func ubrat() throws { try svyazka.ubrat() }
    #endif
}

struct Svyazka {
    let sluzhba: String
    private var imya: [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sluzhba, kSecAttrAccount as String: Klyuch.SCHET] }
    /// Только «есть ли запись»: значение не читается, и macOS ничего не спрашивает.
    func est() -> Bool { SecItemCopyMatching(imya as CFDictionary, nil) == errSecSuccess }
    func chitaj() throws -> String {
        var z = imya, o: CFTypeRef?; z[kSecReturnData as String] = true
        switch SecItemCopyMatching(z as CFDictionary, &o) {
        case errSecSuccess: if let d = o as? Data, let k = String(data: d, encoding: .utf8), !k.isEmpty { return k }; throw Beda(.net_klyucha)
        case errSecItemNotFound: throw Beda(.net_klyucha)
        default: throw Beda(.svyazka)
        }
    }
    func zapishi(_ k: String) throws {
        let d = [kSecValueData as String: Data(k.utf8)]
        var r = SecItemUpdate(imya as CFDictionary, d as CFDictionary)
        if r == errSecItemNotFound { var z = imya; z.merge(d) { $1 }; z[kSecAttrLabel as String] = "Klodik — ключ ElevenLabs"; r = SecItemAdd(z as CFDictionary, nil) }
        guard r == errSecSuccess else { throw Beda(.svyazka) }
    }
    func ubrat() throws { let r = SecItemDelete(imya as CFDictionary); guard r == errSecSuccess || r == errSecItemNotFound else { throw Beda(.svyazka) } }
}

enum Okno {
    /// Без меню «Правка» в окне не работает ⌘V.
    static func prigotov() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let m = NSMenu(), p = NSMenuItem(), e = NSMenu(title: "Правка")
        e.addItem(withTitle: "Вставить", action: #selector(NSText.paste(_:)), keyEquivalent: "v"); e.addItem(withTitle: "Выделить всё", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        p.submenu = e; m.addItem(p); NSApp.mainMenu = m
    }
    static func sdelaj(_ beda: String) -> (NSAlert, NSSecureTextField) {
        let a = NSAlert(), f = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 26))
        a.messageText = "Твой ключ ElevenLabs"; a.informativeText = (beda.isEmpty ? "" : beda + "\n\n") + "Скопируй ключ на сайте ElevenLabs, раздел API Keys, вставь сюда — ⌘V. Он останется только в связке ключей этого Мака."
        f.placeholderString = "Ключ"; f.setAccessibilityLabel("Ключ ElevenLabs"); a.accessoryView = f
        a.addButton(withTitle: "Готово").keyEquivalent = "\r"; a.addButton(withTitle: "Отмена").keyEquivalent = "\u{1b}"; a.window.initialFirstResponder = f; a.layout(); if let v = a.window.contentView { Shrift.pereodet(v) }; return (a, f)
    }
    /// proverit → nil — ключ годится; строка — что не так, окно спросит снова. Отмена и Esc прежний ключ не трогают.
    static func sprosi(_ proverit: (String) -> String?) throws -> String {
        prigotov(); var beda = ""
        while true {
            let (a, f) = sdelaj(beda); NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { throw Beda(.otmena) }
            let k = f.stringValue.trimmingCharacters(in: .whitespacesAndNewlines); f.stringValue = ""; a.window.orderOut(nil)
            if !Klyuch.pohozh(k) { beda = "Это не похоже на ключ. Скопируй его ещё раз."; continue }
            if let b = proverit(k) { beda = b; continue }
            if NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) == k { NSPasteboard.general.clearContents() }      // не оставлять ключ в буфере
            return k
        }
    }
}
