// Канал с чатом: последний ответ чата, файлы для него и — если есть чем звонить — звонок и его слова. Только начинка — вид рисует kanalvid.swift по этим же полям.
// Звонок ведёт отдельная команда: ~/Library/Application Support/Klodik/zvonok.json → {"komanda": "/полный/путь/внутри/той/же/папки"}. Её здесь нет, договор — в ZVONOK.md; без неё всё остальное работает.
// Слова берём из журнала чата командой `razgovor`: звук не слушаем и не распознаём. Слова живут только в памяти: ни в файл, ни в журнал программы, ни в status.
import AppKit

struct Replika: Equatable { let id: String, klod: Bool, t: Double, tekst: String }   // klod — сказал Claude, иначе человек; t — мс

/// Звонок, каким его назвала команда. Неизвестное — nil, а не догадка.
struct Sozvon: Equatable {
    var idet = false, mik: Bool?, golos: Bool?, golosEst = false, chat = "", nachalo = 0.0, svyaz = true, propala = 0, mak = ""   // golosEst — выключатель голоса здесь есть; nachalo — секунды 1970; mak — чат на другом Маке, звонок идёт мостом
    /// Ответ службы или самой команды → звонок; nil — ответа по существу нет. `bylo` держит начало звонка: от округления секунд оно не прыгает.
    static func razbor(_ d: [String: Any], bylo: Sozvon, teper: Double = Date().timeIntervalSince1970) -> Sozvon? {
        guard let z = d["zvonok"] as? Bool else { return nil }; var s = Sozvon(); guard z else { return s }
        s.idet = true; s.mik = d["mikrofon"] as? Bool; s.golosEst = d["golos"] != nil; s.golos = d["golos"] as? Bool; s.chat = d["chat"] as? String ?? ""
        let n = (d["idet"] as? Int).map { teper - Double($0) }, tot = bylo.idet && (bylo.chat == s.chat || s.chat.isEmpty || bylo.chat.isEmpty)
        s.nachalo = tot ? (n.map { abs($0 - bylo.nachalo) > 4 ? $0 : bylo.nachalo } ?? bylo.nachalo) : n ?? teper
        if tot { if s.chat.isEmpty { s.chat = bylo.chat }; if !s.golosEst { s.golosEst = bylo.golosEst; s.golos = bylo.golos } }   // служба про голос молчит — верим последнему ответу самой команды
        if let m = d["most"] as? [String: Any] { s.mak = m["mak"] as? String ?? ""; s.svyaz = m["svyaz"] as? Bool ?? true; s.propala = m["propala_s"] as? Int ?? 0 }
        return s
    }
}

enum SlovaZvonka: Equatable { case net, zhdu, idut, beda(String) }
enum FajlVChat: Equatable { case net, stavlyu(String), vstal(String), skopirovan(String), ne(String, String) }   // имя; skopirovan — в буфере обмена, ⌘V за человеком; у «ne» ещё причина — файлы ждут, пока не вставят или не уберут

/// Запуск команды звонка: без оболочки, короткое окружение, свой срок.
final class Komanda {
    let put: String; init(_ p: String) { put = p }
    private let zamok = NSLock(); private var idut = [Process]()
    func sprosi(_ a: [String], _ srok: Double) -> [String: Any]? {
        let p = Process(), truba = Pipe(), vse = DispatchSemaphore(value: 0); p.executableURL = URL(fileURLWithPath: put); p.arguments = a; p.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        var e = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory(), "LANG": "en_US.UTF-8", "ZVONOK_SROK": String(Int(srok))]; if PROBA { ProcessInfo.processInfo.environment.filter { $0.key.hasPrefix("PROBA_") }.forEach { e[$0] = $1 } }
        p.environment = e; p.standardOutput = truba; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice; p.terminationHandler = { _ in vse.signal() }
        do { try p.run() } catch { return nil }; zamok.withLock { idut.append(p) }; defer { zamok.withLock { idut.removeAll { $0 === p } } }
        let kon = DispatchSemaphore(value: 0), nit = NSLock(); var d = Data()
        DispatchQueue.global(qos: .userInitiated).async { while let k = try? truba.fileHandleForReading.read(upToCount: 16384), !k.isEmpty { nit.withLock { if d.count < 1 << 18 { d.append(k) } } }; kon.signal() }
        if vse.wait(timeout: .now() + srok + 1) != .success { p.terminate(); if vse.wait(timeout: .now() + 1) != .success { kill(p.processIdentifier, SIGKILL) }; return nil }
        _ = kon.wait(timeout: .now() + 1); let o = nit.withLock { d }
        for s in o.split(separator: 10).reversed() where s.first == UInt8(ascii: "{") { return try? JSONSerialization.jsonObject(with: s) as? [String: Any] }
        return nil
    }
    func stoj() { zamok.withLock { idut.forEach { $0.terminate() } } }
}

final class Kanal {
    // Что показывать. Меняется только на главном потоке; после перемены зовётся `stalo`
    private(set) var z = Sozvon(), repliki = [Replika](), slova = SlovaZvonka.net, delo = "", fajl = FajlVChat.net, otvet = "", otvetId = "", znaem = false
    private(set) var beda = ""                              // последняя неудача словами, гаснет сама через 12 с
    private(set) var glavnyj = "", glavnyjImya = ""         // чат, где общаемся, — его называет zhurnal.py
    private(set) var poteryan = false                       // звонок был, а команда о нём молчит дольше ZHDEM: идёт ли — не знаем
    private(set) var videlKogda = 0.0                       // когда видели звонок в последний раз, секунды 1970: на этом часы и стоят
    private(set) var govoritDo = 0.0                        // пока звучит свежая реплика Claude — примерно, по её длине
    var otvetSpryatan = false                               // щёлкнул по облачку — до следующего ответа не показывать
    var stalo: (() -> Void)?, nachalsya: (() -> Void)?

    let est: Bool                                           // облачко, ответ чата и файлы; выключено только в пробах
    let zvonki: Bool                                        // есть команда звонка: иначе Клодик не звонит
    private let k: Komanda, kSlov: Komanda, url: URL?, dela = DispatchQueue(label: "kanal.dela", qos: .userInitiated), glaza = DispatchQueue(label: "kanal.glaza", qos: .utility)
    private var bufer: Timer?, takt: Timer?, sprashivayu = false, krug = 0, otmenaChat: String?, otmenaDo = 0.0, videl = CACurrentMediaTime(), soedinilsya = -10.0, nomer = 0, zhdut = [URL](), zvonil = "", nemo = 0.0, sprosilGolos = 0.0, zvonim = "", chitayu = ""   // chitayu — чей журнал читаем
    private static let PREDEL = 400, ZHDEM = 12.0, NE_SCHITAT = 1.5
    /// Звонок соединился только что: щелчок, который метил в «Отмену», микрофон не выключает.
    var tolkoChto: Bool { z.idet && CACurrentMediaTime() - soedinilsya < Kanal.NE_SCHITAT }

    init() {
        let e = ProcessInfo.processInfo.environment, p = NSHomeDirectory() + "/Library/Application Support/Klodik"
        // Проба берёт команду только из своего окружения: настоящему Claude она позвонить не может
        let put = PROBA ? e["KLODIK_KOMANDA"] ?? "" : ((try? Data(contentsOf: URL(fileURLWithPath: p + "/zvonok.json"))).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }?["komanda"] as? String ?? "")
        zvonki = put.hasPrefix("/") && !put.contains("/../") && FileManager.default.isExecutableFile(atPath: put) && (PROBA || put.hasPrefix(p + "/")); k = Komanda(put); kSlov = Komanda(put); est = zvonki || !PROBA || e["KLODIK_KANAL"] == "1"; znaem = !zvonki
        url = PROBA ? e["KLODIK_SLUZHBA"].flatMap(URL.init(string:)) : nil
    }
    func start() { guard zvonki else { return }; proverit() }
    private func izmenilos() { stalo?() }
    func skazhi(_ x: String) { beda = x; nomer += 1; let n = nomer; DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in guard let self, nomer == n else { return }; beda = ""; izmenilos() }; izmenilos() }

    // MARK: состояние
    /// Идёт звонок — раз в 2 с, нет — раз в 5 с. Есть служба, что уже следит за звонком (в пробах), — спрашиваем её; не отвечает — саму команду. Звонок через мост виден так же.
    private func proverit() {
        takt?.invalidate(); takt = Timer.scheduledTimer(withTimeInterval: z.idet ? 2 : 5, repeats: false) { [weak self] _ in self?.proverit() }; takt?.tolerance = 0.5
        poteryalSverit(); guard !sprashivayu, delo.isEmpty else { return }; sprashivayu = true; let t = CACurrentMediaTime()
        glaza.async { [self] in
            var d = izSluzhby(); let staryj = d?["zvonok"] as? Bool == true && d?["golos"] == nil   // служба про голос молчит — спросить саму команду
            if !(d?["zvonok"] is Bool) || (staryj && t - sprosilGolos > 5) { if staryj { sprosilGolos = t }; if let s = k.sprosi(["sostoyanie"], 3), s["zvonok"] is Bool { d = s } }
            DispatchQueue.main.async { [self] in
                sprashivayu = false; guard delo.isEmpty else { return }   // пока спрашивали, нажали кнопку: её ответ свежее
                guard let n = d.flatMap({ Sozvon.razbor($0, bylo: z) }) else { if nemo == 0 { nemo = t }; poteryalSverit(); if t - nemo > Kanal.ZHDEM, znaem { znaem = false; izmenilos() }; return }   // на миг не ответил — верим прошлому
                novoe(n)
            }
        }
    }
    /// Ни одного ответа о звонке 12 с — «идёт» больше не говорим: часы стоят, можно положить или закрыть. Ответит — покажем, как есть.
    private func poteryalSverit() {
        guard z.idet, !poteryan, delo.isEmpty, nemo > 0, CACurrentMediaTime() - videl > Kanal.ZHDEM else { return }; poteryan = true; znaem = false; govoritDo = 0; izmenilos()
    }
    /// Убрать с экрана пропавший звонок. Команд не шлём: опоздавшее «положить» сняло бы следующий звонок.
    func zakryt() { guard poteryan else { return }; poteryan = false; krug += 1; kSlov.stoj(); slova = .net; z = Sozvon(); beda = ""; izmenilos(); proverit() }
    private func izSluzhby() -> [String: Any]? {
        guard let url else { return nil }; var o: [String: Any]?; let s = DispatchSemaphore(value: 0), t = URLSession(configuration: .ephemeral)
        t.dataTask(with: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 4)) { d, x, _ in if (x as? HTTPURLResponse)?.statusCode == 200, let d { o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] }; s.signal() }.resume(); s.wait(); t.finishTasksAndInvalidate(); return o
    }
    /// `svoj` — это ответ на наше же «позвонить».
    private func novoe(_ n: Sozvon, svoj: Bool = false) {
        let bylZnaem = znaem, bylo = z; znaem = true; poteryan = false; nemo = 0; videl = CACurrentMediaTime(); videlKogda = Date().timeIntervalSince1970; if n.idet, !bylo.idet { soedinilsya = videl }
        guard n != z || !bylZnaem else { return }
        z = n; if n.idet, !n.chat.isEmpty { zvonil = n.chat }
        let slovaIz = n.chat.isEmpty ? glavnyj : n.chat
        if n.idet, !bylo.idet || !slovaIz.isEmpty && !Kanal.tot(chitayu, slovaIz) { if !bylo.idet { nachalsya?() }; slushat() }          // новый звонок — прежние слова больше не нужны
        else if !n.idet, bylo.idet { krug += 1; kSlov.stoj(); slova = .net; govoritDo = 0; proverit() }    // слова остаются до следующего звонка или пока их не закроют
        // Отменил, а он всё же соединился — кладём. Только его: звонок в другом чате начат уже нарочно
        if n.idet, let c = otmenaChat, videl < otmenaDo, Kanal.tot(c, n.chat) || svoj && (c.isEmpty || n.chat.isEmpty) { otmenaChat = nil; polozhit() }
        izmenilos()
    }

    // MARK: слова
    /// Окно Claude не показывает звонок — номера чата нет: читаем главный, где общаемся. В его журнале только слова звонка, чужих не будет.
    /// Один читатель на звонок: команда сама ждёт нового до 9 с. Не вышло — причина на экране и новая попытка через 5 с.
    private func slushat() {
        krug += 1; let n = krug, chat = z.chat.isEmpty ? glavnyj : z.chat, ot = max(0, Int(z.nachalo * 1000)); kSlov.stoj(); repliki = []; slova = .zhdu; chitayu = chat; guard !chat.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async { [self] in
            var mesto: Int?; func zhiv() -> Bool { DispatchQueue.main.sync { krug == n && z.idet } }
            while zhiv() {
                let pervyj = mesto == nil, o = kSlov.sprosi(["razgovor", chat, String(ot)] + (mesto.map { [String($0)] } ?? []), 13)
                guard let o, o["ok"] as? Bool == true, let l = o["repliki"] as? [[String: Any]] else {
                    let p = (o?["oshibka"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Слова звонка пока не приходят."
                    DispatchQueue.main.sync { if krug == n, z.idet, slova != .beda(p) { slova = .beda(p); izmenilos() } }
                    for _ in 0..<25 { usleep(200_000); if !zhiv() { return } }; continue
                }
                mesto = o["mesto"] as? Int ?? mesto
                let novye = l.compactMap { d -> Replika? in guard let id = d["id"] as? String, let t = d["tekst"] as? String, !t.isEmpty else { return nil }; return Replika(id: id, klod: d["kto"] as? String == "klod", t: (d["t"] as? NSNumber)?.doubleValue ?? 0, tekst: t) }
                DispatchQueue.main.sync { if krug == n { prishli(novye, istoriya: pervyj) } }
                if novye.isEmpty { usleep(200_000) }   // команда вернулась сразу и пустой — не крутиться вхолостую
            }
        }
    }
    private func prishli(_ l: [Replika], istoriya: Bool) {
        let est = Set(repliki.map(\.id)), n = l.filter { !est.contains($0.id) }; guard !n.isEmpty || slova != .idut else { return }
        slova = .idut; repliki += n; repliki.sort { $0.t < $1.t }; if repliki.count > Kanal.PREDEL { repliki.removeFirst(repliki.count - Kanal.PREDEL) }
        if !istoriya, let p = n.last { govoritDo = p.klod ? CACurrentMediaTime() + min(8, max(1, Double(p.tekst.count) / 14.5)) : 0 }; izmenilos()
    }
    func zabytSlova() { guard !z.idet else { return }; repliki = []; izmenilos() }

    // MARK: управление
    /// Чат, куда звонить: главный, где общаемся; не назван — где говорили в прошлый раз; иначе решает сама команда.
    var kuda: String { !glavnyj.isEmpty ? glavnyj : zvonil }
    /// Имя чата, где разговор: видно до отправки файла. У чужого звонка имени не знаем.
    var kudaImya: String { z.idet && !z.chat.isEmpty && Vlozhenie.hvost(z.chat) != Vlozhenie.hvost(glavnyj) ? "" : glavnyjImya }
    static func tot(_ a: String, _ b: String) -> Bool { !a.isEmpty && !b.isEmpty && Vlozhenie.hvost(a) == Vlozhenie.hvost(b) }
    var zvonyu: Bool { delo == "Звоню…" }
    /// Одно нажатие по Клодику без звонка.
    func pozvonit() { guard zvonki, delo.isEmpty, !z.idet else { return }; let c = kuda; otmenaChat = nil; zvonim = c; delaj("Звоню…", ["nachat"] + (c.isEmpty ? [] : [c]), "Звонок не начался — нажми ещё раз.") }
    func polozhit() {
        if zvonyu { delo = "Отменяю…"; return izmenilos() }   // нажатие уже ушло: дождёмся ответа и сразу положим
        guard delo.isEmpty, z.idet else { return }; delaj("Кладу трубку…", ["prervat"], "Трубка не положилась — нажми ещё раз.")
    }
    func mikrofon() { guard delo.isEmpty, z.idet, !poteryan else { return }; let v = z.mik == false; delaj(v ? "Включаю микрофон…" : "Выключаю микрофон…", ["mikrofon", v ? "vkl" : "vykl"], "Микрофон не переключился — нажми ещё раз.") }
    func golos() { guard delo.isEmpty, z.idet, !poteryan, z.golosEst else { return }; let v = z.golos == false; delaj(v ? "Включаю голос…" : "Выключаю голос…", ["golos", v ? "vkl" : "vykl"], "Голос не переключился — нажми ещё раз.") }

    private func delaj(_ slova: String, _ a: [String], _ neVyshlo: String) {
        delo = slova; beda = ""; izmenilos()
        dela.async { [self] in
            let o = k.sprosi(a, 25)
            DispatchQueue.main.async { [self] in
                let otmena = delo == "Отменяю…", oshibka = o?["oshibka"] as? String ?? ""; delo = ""
                // Команда сказала, что звонка нет, — следить не за чем; не знает или молчит — ещё 15 с ждём именно этот чат
                if otmena { otmenaChat = o?["zvonok"] as? Bool == false || oshibka.contains("не начался") ? nil : zvonim; otmenaDo = CACurrentMediaTime() + 15 }
                if let o, o["ok"] as? Bool != false, let n = Sozvon.razbor(o, bylo: z) { novoe(n, svoj: a[0] == "nachat") }
                else if !otmena { skazhi(oshibka.isEmpty ? neVyshlo : oshibka) }
                izmenilos(); proverit()
            }
        }
    }

    // MARK: от журнала
    /// Строки zhurnal.py: «chat {"id","imya"}» и «otvet {"id","tekst"}».
    func izZhurnala(_ vid: String, _ json: String) {
        guard let d = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any], let id = d["id"] as? String else { return }
        if vid == "chat" { guard id.range(of: #"^[A-Za-z0-9_-]{0,128}$"#, options: .regularExpression) != nil else { return }; glavnyj = id; glavnyjImya = d["imya"] as? String ?? ""; if z.idet, chitayu.isEmpty, !id.isEmpty { slushat() } }
        else if let t = d["tekst"] as? String, id != otvetId { otvetId = id; otvet = t; otvetSpryatan = false; izmenilos() }
    }

    // MARK: файлы
    /// Бросили на Клодика: встаёт вложением в поле того чата, где разговор; доступа к чужим окнам нет — ложится в буфер обмена, и человек жмёт ⌘V. Отправляет он сам.
    func bros(_ f: [URL]) { guard !f.isEmpty else { return }; if case .stavlyu = fajl { zhdut += f; return }; if case .ne = fajl { zhdut += f.filter { !zhdut.contains($0) } } else { zhdut = f }; vstavit() }
    func vstavit() {
        let f = zhdut; guard !f.isEmpty else { return }; if case .stavlyu = fajl { return }
        let imya = Kanal.imena(f), chat = z.idet && !z.chat.isEmpty ? z.chat : glavnyj, nazv = chat == glavnyj ? glavnyjImya : ""; fajl = .stavlyu(imya); izmenilos()
        Vlozhenie.ochered.async {
            guard Duet.dostup, !chat.isEmpty else { let b = Vlozhenie.skopiruj(f); return DispatchQueue.main.async { [self] in
                if zhdut != f { fajl = .net; return vstavit() }   // пока копировали, бросили ещё — кладём все вместе
                if let p = b.beda { fajl = .ne(imya, p) } else { zhdut = []; fajl = .skopirovan(imya); sledi(b.nomer); Vlozhenie.claudeVpered() }; izmenilos()
            } }
            let b = Vlozhenie.vstav(f, chat: chat, imya: nazv); DispatchQueue.main.async { [self] in
            zhdut.removeAll { b.vstali.contains($0) }; if let p = b.beda { fajl = .ne(Kanal.imena(zhdut), p); return izmenilos() }
            fajl = .vstal(imya); izmenilos(); if !zhdut.isEmpty { return vstavit() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in if self?.fajl == .vstal(imya) { self?.fajl = .net; self?.izmenilos() } }
        } }
    }
    /// Подсказка про ⌘V верна, пока в буфере наш файл: скопировал другое или прошла минута — её нет. Содержимое буфера не читаем, только его номер.
    private func sledi(_ nomer: Int) {
        let do_ = CACurrentMediaTime() + 60; bufer?.invalidate(); bufer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] t in
            guard let self, case .skopirovan = fajl else { return t.invalidate() }; if Vlozhenie.bufer.changeCount != nomer || CACurrentMediaTime() > do_ { t.invalidate(); fajl = .net; izmenilos() }
        }
    }
    func ubratFajl() { if case .stavlyu = fajl { return }; Vlozhenie.zabud(); zhdut = []; fajl = .net; izmenilos() }
    static func imena(_ f: [URL]) -> String { let n = f.count, d = n % 10, s = n % 100; return n == 1 ? f[0].lastPathComponent : "\(n) " + (d == 1 && s != 11 ? "файл" : (2...4).contains(d) && !(12...14).contains(s) ? "файла" : "файлов") }

    /// Для проверки и status: без единого слова разговора.
    var svodka: [String: Any] {
        var f = "", s = ""; switch fajl { case .net: break; case .stavlyu: f = "stavlyu"; case .vstal: f = "vstal"; case .skopirovan: f = "skopirovan"; case .ne(_, let p): f = "ne: " + p }
        switch slova { case .net: break; case .zhdu: s = "zhdu"; case .idut: s = "idut"; case .beda(let p): s = "beda: " + p }
        return ["est": est, "zvonki": zvonki, "znaem": znaem, "poteryan": poteryan, "idet": z.idet, "mik": z.mik as Any? ?? NSNull(), "golos": z.golos as Any? ?? NSNull(), "golosEst": z.golosEst, "delo": delo, "beda": beda, "slova": s, "replik": repliki.count, "fajl": f, "zhdut": zhdut.count, "glavnyj": !glavnyj.isEmpty, "otvet": otvet.count, "svyaz": z.svyaz, "mak": z.mak]
    }
}
