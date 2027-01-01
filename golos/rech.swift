// Произнести текст выбранным голосом. Любой отказ возвращает непрочитанный остаток: дальше говорит родной голос.
import Foundation

/// Говорит кто-то один. Замок держит сам процесс: упал — замок снят.
enum Zamok {
    private static var f: String { Papka.fajl("govorit.pid") }
    static func zanyat() throws -> Int32 {
        try Papka.sozdaj(); let d = open(f, O_CREAT | O_RDWR | O_CLOEXEC, 0o600); guard d >= 0 else { throw Beda(.zapis) }
        guard flock(d, LOCK_EX | LOCK_NB) == 0 else { close(d); throw Beda(.uzhe_govorit) }
        ftruncate(d, 0); let p = "\(getpid())"; pwrite(d, p, p.utf8.count, 0); return d
    }
    static func kto() -> pid_t? {
        let d = open(f, O_RDONLY | O_CLOEXEC); guard d >= 0 else { return nil }; defer { close(d) }
        if flock(d, LOCK_SH | LOCK_NB) == 0 { return nil }
        var b = [UInt8](repeating: 0, count: 16); let n = pread(d, &b, 15, 0); return n > 0 ? pid_t(String(decoding: b[..<n], as: UTF8.self)) : nil
    }
    @discardableResult static func stop() -> Bool {
        guard let p = kto(), p > 1 else { return false }; kill(p, SIGTERM); for _ in 0..<100 where kto() == p { usleep(10_000) }; return true
    }
}

final class Rech {
    private let g: Golos, skorost: Double, proba: Bool, set: Eleven, start = Date(), z = NSLock()
    private var v: Vyvod?, stoj = false, signaly = [DispatchSourceSignal](), pervyj: Double?
    var nachalos: ((Int) -> Void)?
    init(_ g: Golos, klyuch: String, skorost: Double, proba: Bool) {
        self.g = g; self.skorost = skorost; self.proba = proba; set = Eleven(klyuch)
        for n in [SIGTERM, SIGINT] { signal(n, SIG_IGN); let s = DispatchSource.makeSignalSource(signal: n, queue: .global(qos: .userInteractive)); s.setEventHandler { [weak self] in self?.stop() }; s.resume(); signaly.append(s) }
    }
    func stop() { z.lock(); stoj = true; let v = v; z.unlock(); set.otmena(); v?.stop() }
    private var vstali: Bool { z.lock(); defer { z.unlock() }; return stoj }
    private static func vyvod(_ s: Double) throws -> Vyvod {
        #if PROBA
        return Tiho()
        #else
        return try Proigr(skorost: s)
        #endif
    }
    /// → nil, если прочитано всё; иначе беда и текст, который ещё не прозвучал.
    func skazhi(_ kuski: [String]) -> (Beda, String)? {
        defer { set.zakroj() }
        var i = 0, zvukBeda: Beda?
        func beda(_ b: Beda) -> (Beda, String) { (b, kuski[i...].joined(separator: " ")) }
        do {
            let vy = try Self.vyvod(skorost); z.lock(); v = vy; let uzhe = stoj; z.unlock(); if uzhe { throw Beda(.ostanovleno) }
            defer { vy.stop() }
            while i < kuski.count {
                while vy.zhdet() > 5, !vstali { usleep(30_000) }      // вперёд — не больше пяти секунд: перебили, остальное не оплачено
                if vstali { throw Beda(.ostanovleno) }
                let t = kuski[i], n = t.count
                guard try Hranitel.zajmi(n) else { try? vy.dozhdis(); throw Beda(.predel) }
                do {
                    let k = try set.ozvuch(t, g) { [self] x in
                        if pervyj == nil { pervyj = Date().timeIntervalSince(start); nachalos?(Int(pervyj! * 1000)) }
                        do { try vy.dobav(x) } catch { zvukBeda = Beda(.zvuk); DispatchQueue.global().async { self.set.otmena() } }
                    }
                    if k > 0 { try Hranitel.otmet(kreditov: k) }
                } catch let b as Beda {
                    if !b.otpravleno { try Hranitel.verni(n) }
                    if let zvukBeda { throw zvukBeda }
                    if b.vid != .ostanovleno { try? vy.dozhdis() }; throw b
                }
                i += 1
            }
            try vy.dozhdis(); if vstali { throw Beda(.ostanovleno) }
            try Hranitel.otmet(otvet: !proba, proba: proba); return nil
        } catch let b as Beda {
            // Беда счёта или пропал выбранный голос — выбор уходит на родной. Сеть и занятость — только этот ответ.
            if b.nadolgo || b.vid == .golosa_net { try? Hranitel.pravka { s in if s.vybran != nil, b.nadolgo || s.vybran?.id == self.g.id { Hranitel.naRodnoj(&s, b.vid.rawValue) } } }
            return beda(b)
        } catch { return beda(Beda(.zapis)) }
    }
}
