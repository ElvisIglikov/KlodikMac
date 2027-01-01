// Голос ElevenLabs для чтения ответов вслух: пульт зовёт отдельную программу ../golos (стык — ../golos/STYK.md). В звонке Claude голос родной, его не меняем.
// Ключ вводится в окне самой программы, пульт его не видит. Читаем только последнюю реплику Клода из окна Duet и только по нажатию.
import AppKit

final class Golosa: NSObject {
    struct Golos: Equatable { let id: String, imya: String, vid: String }
    var stalo: (() -> Void)?, beda: ((String) -> Void)?, uberiPult: (() -> Void)?, verniPult: (() -> Void)?
    private(set) var klyuch = false, vybran: Golos?, spisok = [Golos](), pochemu = "", chitaet = false, zhdu = false, gruzhu = false, probuyu = ""   // probuyu — чей голос сейчас звучит в пробе; pochemu — отчего вернулся родной
    static let put = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("golos")
    static var est: Bool { put.map { FileManager.default.isExecutableFile(atPath: $0.path) } ?? false }

    /// Последняя строка ответа — итог.
    private func zovi(_ a: [String], vhod: [String: Any]? = nil, _ gotovo: @escaping ([String: Any]) -> Void) {
        guard Golosa.est, let u = Golosa.put else { return gotovo([:]) }; let p = Process(), iz = Pipe(), v = Pipe(); p.executableURL = u; p.arguments = a; p.standardOutput = iz; p.standardError = FileHandle.nullDevice; p.standardInput = v
        do { try p.run() } catch { return gotovo(["slova": "Голос не запустился"]) }
        DispatchQueue.global().async {
            if let d = vhod, let j = try? JSONSerialization.data(withJSONObject: d) { try? v.fileHandleForWriting.write(contentsOf: j) }; try? v.fileHandleForWriting.close()
            let t = iz.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
            let o = t.split(separator: 10).last.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]; DispatchQueue.main.async { gotovo(o) }
        }
    }
    private func vyshlo(_ o: [String: Any]) -> Bool { o["ok"] as? Bool == true }
    private func sam(_ o: [String: Any]) -> Bool { ["otmena", "ostanovleno"].contains(o["prichina"] as? String ?? "") }   // остановил или передумал человек — говорить не о чем
    private func itog(_ o: [String: Any]) { if !vyshlo(o), !sam(o) { let s = o["slova"] as? String ?? ""; beda?(s.isEmpty ? "Голос не ответил, попробуй ещё раз" : s) } }
    /// «George - Warm, Captivating Storyteller» → «George»: в пульте короткое имя.
    private func golos(_ g: [String: Any]?) -> Golos? {
        guard let g, let id = g["id"] as? String, let n = g["imya"] as? String else { return nil }
        let pol = ["female": "женский", "male": "мужской"][g["pol"] as? String ?? ""] ?? ""; return Golos(id: id, imya: n.components(separatedBy: " - ")[0], vid: pol)
    }
    private func prinyat(_ o: [String: Any]) { guard vyshlo(o) else { return }; klyuch = o["klyuch"] as? Bool ?? false; vybran = o["zvuchit"] as? String == "vybrannyj" ? golos(o["golos"] as? [String: Any]) : nil; pochemu = o["slova"] as? String ?? ""; if !klyuch { spisok = [] } }
    func sprosi() { zovi(["status"]) { [self] o in prinyat(o); stalo?() } }
    private func delo(_ a: [String]) { guard !zhdu else { return }; zhdu = true; stalo?(); zovi(a) { [self] o in zhdu = false; itog(o); prinyat(o); sprosi() } }

    /// Окно ключа — системное и ниже пульта: пульт на это время уходит, потом возвращается со списком голосов.
    func vvestiKlyuch() {
        guard !zhdu else { return }; zhdu = true; uberiPult?()
        zovi(["klyuch"]) { [self] o in zhdu = false; prinyat(o); if vyshlo(o) || !sam(o) { verniPult?(); itog(o); if klyuch { zagruzi() } }; stalo?() }
    }
    func ubratKlyuch() { delo(["klyuch-ubrat"]) }
    func rodnoj() { delo(["rodnoj"]) }
    func vybrat(_ id: String) { delo(["vybrat", id]) }
    func zagruzi() {
        guard klyuch, !gruzhu else { return }; gruzhu = true; stalo?()
        zovi(["golosa"]) { [self] o in gruzhu = false; if vyshlo(o) { spisok = (o["golosa"] as? [[String: Any]] ?? []).compactMap(golos) } else { itog(o); sprosi() }; stalo?() }
    }
    /// Короткая фраза этим голосом; ещё раз — замолчать.
    func proba(_ id: String) {
        if !probuyu.isEmpty { return stoj() }; guard !chitaet else { return }
        probuyu = id; stalo?(); zovi(["proba", id]) { [self] o in probuyu = ""; itog(o); sprosi() }
    }
    func chitaj(_ t: String) {
        guard !chitaet, probuyu.isEmpty else { return stoj() }; guard !t.isEmpty else { beda?("Не вижу ответа: открой чат в Claude Duet"); return }
        chitaet = true; stalo?(); zovi(["skazhi"], vhod: ["kto": "claude", "tekst": t]) { [self] o in chitaet = false; itog(o); sprosi() }
    }
    var zvuchit: Bool { chitaet || !probuyu.isEmpty }
    func stoj() { guard zvuchit else { return }; zovi(["stop"]) { _ in } }
}
