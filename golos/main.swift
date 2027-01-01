// golos — голос Клодика. Команда → одна строка JSON (у skazhi и proba перед итогом ещё строка «звук пошёл»). Описание — STYK.md.
import AppKit

setvbuf(stdout, nil, _IOLBF, 0); signal(SIGPIPE, SIG_IGN); umask(0o077)
let A = Array(CommandLine.arguments.dropFirst())
func json(_ d: [String: Any]) { print(String(decoding: (try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data("{\"ok\":false}".utf8), as: UTF8.self)) }
func otkaz(_ b: Beda, _ dop: [String: Any] = [:]) -> Never { json(["ok": false, "prichina": b.vid.rawValue, "slova": b.slova].merging(dop) { $1 }); exit(b.vid == .vvod ? 2 : 1) }
func chislo(_ x: Double) -> NSDecimalNumber { NSDecimalNumber(string: "\(x)") }      // 0.7, а не 0.69999
func opis(_ g: Golos) -> [String: Any] { ["id": g.id, "imya": g.imya, "yazyk": g.yazyk, "pol": g.pol, "vid": g.vid] }

struct Spisok: Codable { var golosa: [Golos], skryto: Int, kogda: Date }
func pamyat() -> Spisok? { FileManager.default.contents(atPath: Papka.fajl("golosa.json")).flatMap { try? JSONDecoder().decode(Spisok.self, from: $0) } }
func svezhij(_ k: String) throws -> Spisok {
    let e = Eleven(k); defer { e.zakroj() }; let (g, n) = try e.golosa(), s = Spisok(golosa: g, skryto: n, kogda: Date())
    try Papka.sozdaj(); try Papka.zapishi("golosa.json", JSONEncoder().encode(s)); return s
}
func status() throws -> [String: Any] {
    let s = try Hranitel.chitaj(), k = Klyuch.est(), m = s.mesyacy[Hranitel.mesyac()] ?? Mesyac(), nash = s.vybran != nil && k
    let p = nash ? "" : s.vybran != nil ? "net_klyucha" : s.prichina == "predel" && m.simvolov == 0 && s.predel > 0 ? "" : s.prichina      // новый месяц — старый отказ не показываем
    var r: [String: Any] = ["ok": true, "klyuch": k, "zvuchit": nash ? "vybrannyj" : "rodnoj", "prichina": p, "slova": Beda.Vid(rawValue: p).map { Beda($0).slova } ?? "", "skorost": chislo(s.skorost), "skorost_ot": chislo(Sost.SKOROSTI.lowerBound), "skorost_do": chislo(Sost.SKOROSTI.upperBound),
        "predel": s.predel, "ostalos": max(0, s.predel - m.simvolov), "rashod": ["mesyac": Hranitel.mesyac(), "simvolov": m.simvolov, "kreditov": m.kreditov, "otvetov": m.otvetov, "prob": m.prob], "govorit": Zamok.kto() != nil, "gde": ["chtenie_otvetov": true, "zvonok": false]]
    r["golos"] = s.vybran.map(opis); r["prezhnij"] = s.prezhnij.map(opis); return r
}
/// Проверка нового ключа: nil — годится, строка — что сказать человеку. Сети нет — ключ принимаем, проверится первым делом.
func proverka(_ k: String) -> (String?, Bool) {
    do { _ = try svezhij(k); return (nil, true) } catch let b as Beda where [.klyuch_nevernyj, .klyuchu_net_prav].contains(b.vid) { return (b.slova, false) } catch { return (nil, false) }
}
func sohrani(_ k: String, _ provereno: Bool) throws {
    try Klyuch.zapishi(k); if !provereno { unlink(Papka.fajl("golosa.json")) }      // список прежнего счёта чужому ключу не подходит
    try Hranitel.pravka { s in if ["net_klyucha", "klyuch_nevernyj", "klyuchu_net_prav", "konchilis_simvoly"].contains(s.prichina) { s.prichina = "" } }
    json(try status().merging(["provereno": provereno]) { $1 })
}
func govori(_ g: Golos, _ kuski: [String], proba: Bool, _ s: Sost) throws -> Never {
    let k: String
    do { k = try Klyuch.chitaj() } catch let b as Beda { if b.nadolgo { try? Hranitel.pravka { if $0.vybran != nil { Hranitel.naRodnoj(&$0, b.vid.rawValue) } } }; otkaz(b, ["govorit": "rodnoj", "ostatok": kuski.joined(separator: " ")]) }
    let zamok = try Zamok.zanyat(); defer { close(zamok) }
    let r = Rech(g, klyuch: k, skorost: s.skorost, proba: proba); r.nachalos = { json(["sobytie": "zvuk", "do_zvuka_ms": $0]) }
    if let (b, o) = r.skazhi(kuski) { otkaz(b, b.vid == .ostanovleno ? ["ostatok": o] : ["govorit": "rodnoj", "ostatok": o]) }
    json(["ok": true, "simvolov": kuski.reduce(0) { $0 + $1.count }]); exit(0)
}

let PROBNAYA = "Привет, это я, Клод. Вот так звучит мой новый голос."      // своя фраза: чужие слова в пробу не попадают
do {
    switch A.first ?? "pomoshch" {
    case "status" where A.count == 1: json(try status())
    case "klyuch" where A.count == 1:
        var ok = false; let k = try Okno.sprosi { k in let (b, p) = proverka(k); ok = p; return b }; try sohrani(k, ok)
    case "klyuch-ubrat" where A.count == 1:
        Zamok.stop(); try Klyuch.ubrat(); unlink(Papka.fajl("golosa.json")); try Hranitel.pravka { if $0.vybran != nil { Hranitel.naRodnoj(&$0, "net_klyucha") } }; json(try status())
    case "golosa" where A.count == 1:
        var s: Spisok, staryj = "", slova = ""
        do { s = try svezhij(try Klyuch.chitaj()) } catch let b as Beda { guard [.net_seti, .sboj_servera, .zanyato].contains(b.vid), let p = pamyat() else { throw b }; s = p; staryj = b.vid.rawValue; slova = b.slova }
        json(["ok": true, "golosa": s.golosa.map(opis), "skryto": s.skryto, "iz_pamyati": !staryj.isEmpty, "prichina": staryj, "slova": !slova.isEmpty ? "Связи нет, список прежний." : s.golosa.isEmpty ? "На этом счёте нет подходящих голосов." : "", "kogda": ISO8601DateFormatter().string(from: s.kogda)])
    case "vybrat" where A.count == 2:
        guard Klyuch.est() else { throw Beda(.net_klyucha) }
        guard let g = (try pamyat() ?? svezhij(Klyuch.chitaj())).golosa.first(where: { $0.id == A[1] }) else { throw Beda(.golosa_net) }
        try Hranitel.pravka { s in guard (s.mesyacy[Hranitel.mesyac()]?.simvolov ?? 0) < s.predel else { throw Beda(.predel) }; s.vybran = g; s.prichina = "" }; json(try status())
    case "rodnoj" where A.count == 1: Zamok.stop(); try Hranitel.pravka { Hranitel.naRodnoj(&$0, "") }; json(try status())
    case "skorost" where A.count == 2:
        guard let x = Double(A[1].replacingOccurrences(of: ",", with: ".")), Sost.SKOROSTI.contains(x) else { throw Beda(.vvod) }
        try Hranitel.pravka { $0.skorost = (x * 100).rounded() / 100 }; json(try status())
    case "predel" where A.count == 2:
        guard let n = Int(A[1]), (0...10_000_000).contains(n) else { throw Beda(.vvod) }
        try Hranitel.pravka { s in s.predel = n; let m = s.mesyacy[Hranitel.mesyac()]?.simvolov ?? 0; if m >= n { if s.vybran != nil { Hranitel.naRodnoj(&s, "predel") } } else if s.prichina == "predel" { s.prichina = "" } }; json(try status())
    case "balans" where A.count == 1: let e = Eleven(try Klyuch.chitaj()); json(try e.balans().merging(["ok": true]) { $1 })
    case "proba" where A.count <= 2:
        let s = try Hranitel.chitaj(); guard Klyuch.est() else { throw Beda(.net_klyucha) }
        guard let g = A.count == 2 ? try (pamyat() ?? svezhij(Klyuch.chitaj())).golosa.first(where: { $0.id == A[1] }) : s.vybran else { throw Beda(A.count == 2 ? .golosa_net : .rodnoj) }
        try govori(g, [PROBNAYA], proba: true, s)
    case "skazhi" where A.count == 1:
        guard let j = (try? JSONSerialization.jsonObject(with: FileHandle.standardInput.readDataToEndOfFile())) as? [String: Any], j["kto"] as? String == "claude", let t = j["tekst"] as? String else { throw Beda(.vvod) }
        let s = try Hranitel.chitaj(), c = Chistka.ubrat(t), k = Chistka.kuski(c); guard !k.isEmpty else { throw Beda(.pusto) }
        guard let g = s.vybran else { otkaz(Beda(.rodnoj), ["govorit": "rodnoj", "ostatok": c]) }
        guard c.count <= Chistka.DLINA else { otkaz(Beda(.dlinno), ["govorit": "rodnoj", "ostatok": c]) }
        try govori(g, k, proba: false, s)
    case "stop" where A.count == 1: json(["ok": true, "govoril": Zamok.stop()])
    case "pomoshch": print("golos status | klyuch | klyuch-ubrat | golosa | proba [id] | vybrat id | rodnoj | skorost 0.7–1.3 | predel символов | balans | skazhi (JSON на вход) | stop — см. STYK.md")
    #if PROBA
    case "vvod": let k = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self); guard Klyuch.pohozh(k) else { throw Beda(.vvod) }; let (b, p) = proverka(k); if b != nil { throw Beda(.klyuch_nevernyj) }; try sohrani(k, p)
    case "chistka": let c = Chistka.ubrat(String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)); json(["t": c, "kuski": Chistka.kuski(c)])
    case "samoproverka": try samoproverka(A.dropFirst().first ?? "")
    #endif
    default: throw Beda(.vvod)
    }
} catch let b as Beda { otkaz(b) } catch { otkaz(Beda(.zapis)) }
