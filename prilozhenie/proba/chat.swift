// Подставной «чат Claude» для test_vlozhenie.py: невидимые окна с полем ProseMirror и меню «Вставить» из отдельного буфера обмена. Настоящий Claude и настоящий буфер обмена не участвуют.
//   chat ПАПКА БУФЕР РЕЖИМ АДРЕС…    что делал — в ПАПКА/chat.log;   chat bufer БУФЕР [слова] — положить слова или прочитать, что лежит
// Режим: norm — кнопка с именем файла; medlenno — она же через 12 с; chuzhaya — файла нет, рядом появилась «Stop»; zhaloba — фраза с именем файла; miniatyura — картинка без имени; molcha — ничего.
import AppKit
let a = CommandLine.arguments
if a[1] == "bufer" {
    let b = NSPasteboard(name: .init(a[2])); if a.count > 3 { b.clearContents(); b.setString(a[3], forType: .string) }
    print(b.string(forType: .string) ?? "", (b.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []).map(\.lastPathComponent).joined(separator: ",")); exit(0)
}
let pb = NSPasteboard(name: .init(a[2]))
func log(_ s: String) { let p = a[1] + "/chat.log"; if !FileManager.default.fileExists(atPath: p) { FileManager.default.createFile(atPath: p, contents: nil) }; let h = FileHandle(forWritingAtPath: p)!; h.seekToEndOfFile(); h.write(Data((s + "\n").utf8)); h.closeFile() }
final class Pole: NSTextView {
    override func accessibilityAttributeNames() -> [NSAccessibility.Attribute] { super.accessibilityAttributeNames() + [.init(rawValue: "AXDOMClassList")] }
    override func accessibilityAttributeValue(_ x: NSAccessibility.Attribute) -> Any? { x.rawValue == "AXDOMClassList" ? ["ProseMirror"] : x == .focused ? (window?.firstResponder === self) : super.accessibilityAttributeValue(x) }
    override func accessibilityIsAttributeSettable(_ x: NSAccessibility.Attribute) -> Bool { x == .focused ? true : super.accessibilityIsAttributeSettable(x) }
    override func accessibilitySetValue(_ v: Any?, forAttribute x: NSAccessibility.Attribute) { if x == .focused { window?.makeFirstResponder(self) } else { super.accessibilitySetValue(v, forAttribute: x) } }
}
final class Okno: NSWindow {
    var url = ""; override func accessibilityDocument() -> String? { url }; override var canBecomeKey: Bool { true }
    override func accessibilityPerformRaise() -> Bool { glavnoe = self; return true }
    override func accessibilityPerformAction(_ x: NSAccessibility.Action) { if x == .raise { glavnoe = self } else { super.accessibilityPerformAction(x) } }
}
weak var glavnoe: Okno?
final class Del: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    var okna = [(Okno, Pole)]()
    func validateMenuItem(_: NSMenuItem) -> Bool { true }
    func applicationDidFinishLaunching(_: Notification) {
        let m = NSMenu(), p = NSMenuItem(), e = NSMenuItem(title: "Edit", action: nil, keyEquivalent: ""), v = NSMenuItem(title: "Paste", action: #selector(vstavit), keyEquivalent: "v"); p.submenu = NSMenu(title: "App"); e.submenu = NSMenu(title: "Edit"); v.target = self; e.submenu!.addItem(v); m.addItem(p); m.addItem(e); NSApp.mainMenu = m
        for u in a[4...] {
            let w = Okno(contentRect: NSRect(x: 50, y: 50, width: 500, height: 200), styleMask: [.titled], backing: .buffered, defer: false); w.url = u; w.alphaValue = 0; w.ignoresMouseEvents = true; w.hasShadow = false; w.isReleasedWhenClosed = false
            let p = Pole(frame: NSRect(x: 0, y: 0, width: 500, height: 60)); p.string = "набранный текст"; p.setAccessibilityRole(.textArea); w.contentView!.addSubview(p); w.orderBack(nil); okna.append((w, p))
        }
        log("gotov")
    }
    func knopka(_ w: NSWindow, _ t: String) { let b = NSButton(title: t, target: nil, action: nil); b.frame = NSRect(x: 5, y: 80, width: 400, height: 24); w.contentView!.addSubview(b) }
    @objc func vstavit() {
        let f = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []).map(\.lastPathComponent), w = glavnoe ?? okna[0].0
        log("vstavka \(w.url.split(separator: "/").last!) \(f.joined(separator: ",")) | \(okna.first { $0.0 === w }!.1.string)")
        switch a[3] {
        case "medlenno": DispatchQueue.main.asyncAfter(deadline: .now() + 12) { for x in f { self.knopka(w, "Remove " + x) }; log("poyavilsya") }
        case "chuzhaya": knopka(w, "Stop")
        case "zhaloba": let t = NSTextField(labelWithString: f.joined() + " — этот файл не подходит: он больше, чем чат может принять за раз"); t.frame = NSRect(x: 5, y: 110, width: 480, height: 20); w.contentView!.addSubview(t)
        case "miniatyura": let i = NSImageView(frame: NSRect(x: 5, y: 110, width: 64, height: 64)); i.image = NSImage(size: NSSize(width: 64, height: 64)); w.contentView!.addSubview(i)
        case "molcha": break
        default: for x in f { knopka(w, "Remove " + x) }
        }
    }
}
let app = NSApplication.shared; app.setActivationPolicy(.accessory); let d = Del(); app.delegate = d; app.run()
