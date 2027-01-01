// Выбор голоса, скорость, расход по месяцам и предел. Ключа, слов и звука здесь нет: в файле только имя голоса и числа.
import Foundation

struct Golos: Codable, Equatable { let id: String, imya: String; var yazyk = "", pol = "", vid = "" }
struct Mesyac: Codable { var simvolov = 0, kreditov = 0, otvetov = 0, prob = 0 }
struct Sost: Codable {
    static let PREDEL = 30_000, SKOROSTI = 0.7...1.3
    var vybran: Golos?, prezhnij: Golos?, skorost = 1.0, predel = Sost.PREDEL, prichina = "", mesyacy = [String: Mesyac]()
}

enum Papka {
    #if PROBA
    static let put = ProcessInfo.processInfo.environment["KLODIK_PROBA_PAPKA"]!      // пробная сборка живёт только в папке теста
    #else
    static let put = NSHomeDirectory() + "/Library/Application Support/Klodik/golos"
    #endif
    static func fajl(_ i: String) -> String { put + "/" + i }
    static func sozdaj() throws { try FileManager.default.createDirectory(atPath: put, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }
    static func zapishi(_ i: String, _ d: Data) throws {
        let vr = fajl(".\(i).\(getpid())")
        guard FileManager.default.createFile(atPath: vr, contents: d, attributes: [.posixPermissions: 0o600]), rename(vr, fajl(i)) == 0 else { unlink(vr); throw Beda(.zapis) }
    }
}

enum Hranitel {
    static func mesyac(_ d: Date = Date()) -> String {
        #if PROBA
        if let m = ProcessInfo.processInfo.environment["KLODIK_PROBA_MESYAC"] { return m }
        #endif
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: d); return String(format: "%04d-%02d", c.year!, c.month!)
    }
    /// Файла нет — всё по умолчанию. Файл испорчен — отказ, а не нули: иначе предел начался бы заново.
    static func chitaj() throws -> Sost {
        guard let d = FileManager.default.contents(atPath: Papka.fajl("sost.json")) else {
            if FileManager.default.fileExists(atPath: Papka.fajl("sost.json")) { throw Beda(.zapis) }; return Sost()
        }
        do { return try JSONDecoder().decode(Sost.self, from: d) } catch { throw Beda(.zapis) }
    }
    /// Прочитать, поправить и записать под замком: два процесса не потеряют счёт друг друга.
    @discardableResult static func pravka<T>(_ f: (inout Sost) throws -> T) throws -> T {
        try Papka.sozdaj()
        let z = open(Papka.fajl("sost.zamok"), O_CREAT | O_RDWR | O_CLOEXEC, 0o600); guard z >= 0 else { throw Beda(.zapis) }; defer { close(z) }
        guard flock(z, LOCK_EX) == 0 else { throw Beda(.zapis) }
        var s = try chitaj(); let r = try f(&s)
        for k in s.mesyacy.keys.sorted().dropLast(13) { s.mesyacy[k] = nil }
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; try Papka.zapishi("sost.json", e.encode(s)); return r
    }
    /// Место под символы занимается ДО отправки. Не влезает — ничего не уходит, а выбор сам возвращается к родному голосу.
    static func zajmi(_ n: Int) throws -> Bool {
        try pravka { s in
            var m = s.mesyacy[mesyac()] ?? Mesyac()
            guard m.simvolov + n <= s.predel else { naRodnoj(&s, "predel"); return false }
            m.simvolov += n; s.mesyacy[mesyac()] = m; return true
        }
    }
    static func verni(_ n: Int) throws { try pravka { s in if var m = s.mesyacy[mesyac()] { m.simvolov = max(0, m.simvolov - n); s.mesyacy[mesyac()] = m } } }
    static func otmet(kreditov: Int = 0, otvet: Bool = false, proba: Bool = false) throws {
        try pravka { s in var m = s.mesyacy[mesyac()] ?? Mesyac(); m.kreditov += kreditov; if otvet { m.otvetov += 1 }; if proba { m.prob += 1 }; s.mesyacy[mesyac()] = m; if m.simvolov >= s.predel, s.vybran != nil { naRodnoj(&s, "predel") } }
    }
    static func naRodnoj(_ s: inout Sost, _ prichina: String) { if let v = s.vybran { s.prezhnij = v }; s.vybran = nil; s.prichina = prichina }
}
