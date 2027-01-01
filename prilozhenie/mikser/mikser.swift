// Микшер: громкость Мака — всегда; Клод отдельно, остальное отдельно и тёплый голос — когда человек разрешит Клодику «Запись системного звука».
// Без разрешения ничего не перехватывает и в пульте этих ползунков нет. Всё на 100 % и голос обычный — перехвата тоже нет. На диск звук не пишется.
import AppKit
import CoreAudio

/// Громкость Мака — та же, что у клавиш F10–F12.
enum Gromkost {
    private static let glavnaya = AudioObjectPropertySelector(0x766D_7663)   // 'vmvc'
    private static var vyhod: AudioObjectID { svojstvo(SISTEMA, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)) ?? 0 }
    private static func menjaetsja(_ s: AudioObjectPropertySelector) -> Bool { var a = adr(s, kAudioObjectPropertyScopeOutput), d = DarwinBoolean(false); return AudioObjectHasProperty(vyhod, &a) && AudioObjectIsPropertySettable(vyhod, &a, &d) == noErr && d.boolValue }
    /// nil — у этого выхода громкость с Мака не меняется (телевизор, часть мониторов).
    static func skolko() -> Double? { menjaetsja(glavnaya) ? svojstvo(vyhod, glavnaya, Float32(0), kAudioObjectPropertyScopeOutput).map(Double.init) : nil }
    static func postav(_ v: Double) { var a = adr(glavnaya, kAudioObjectPropertyScopeOutput), x = Float32(min(max(v, 0), 1)); AudioObjectSetPropertyData(vyhod, &a, 0, nil, 4, &x); if v > 0, zaglushen() == true { zaglushi(false) } }
    static func zaglushen() -> Bool? { menjaetsja(kAudioDevicePropertyMute) ? svojstvo(vyhod, kAudioDevicePropertyMute, UInt32(0), kAudioObjectPropertyScopeOutput).map { $0 != 0 } : nil }
    static func zaglushi(_ da: Bool) { var a = adr(kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput), x: UInt32 = da ? 1 : 0; AudioObjectSetPropertyData(vyhod, &a, 0, nil, 4, &x) }
}

/// Громкость и окраска одного потока. Меняется плавно, без щелчков.
final class Usilenie {
    static let KADROV = 4096
    enum Golos: Int, CaseIterable { case obychnyj, tyoplyj, ryadom; var imya: String { ["Обычный", "Тёплый", "Рядом"][rawValue] } }
    struct Polka { var b0: Float = 1, b1: Float = 0, b2: Float = 0, a1: Float = 0, a2: Float = 0, z = [Float](repeating: 0, count: 4)
        init(_ f: Double, _ db: Double, _ sr: Double, niz: Bool) {
            let A = pow(10, db / 40), w = 2 * Double.pi * f / sr, c = cos(w), k = 2 * sqrt(A) * sin(w) / 2 * sqrt(2), z = niz ? 1.0 : -1.0, a0 = (A + 1) + z * (A - 1) * c + k
            b0 = Float(A * ((A + 1) - z * (A - 1) * c + k) / a0); b1 = Float(z * 2 * A * ((A - 1) - z * (A + 1) * c) / a0); b2 = Float(A * ((A + 1) - z * (A - 1) * c - k) / a0)
            a1 = Float(-z * 2 * ((A - 1) + z * (A + 1) * c) / a0); a2 = Float(((A + 1) + z * (A - 1) * c - k) / a0)
        }
        @inline(__always) mutating func shag(_ x: Float, _ i: Int) -> Float { let y = b0 * x + z[i]; z[i] = b1 * x - a1 * y + z[i + 1]; z[i + 1] = b2 * x - a2 * y; return y }
    }
    let sr: Float; fileprivate var cel: Float = 1, sejchas: Float = 1; private var polki = [Polka](), okraska: Float = 0
    init(_ sr: Double, _ g: Golos) {
        self.sr = Float(sr)
        switch g { case .obychnyj: break; case .tyoplyj: polki = [Polka(220, 4, sr, niz: true), Polka(4200, -3.8, sr, niz: false)]; okraska = 0.22; case .ryadom: polki = [Polka(160, 6, sr, niz: true), Polka(6000, 1.5, sr, niz: false)]; okraska = 0.12 }
    }
    func gromko(_ v: Double) { cel = Float(v * v) }   // на слух ровно: половина ползунка — вдвое тише
    func rabota(_ a: UnsafeMutablePointer<Float>, _ b: UnsafeMutablePointer<Float>, _ n: Int) {
        let sh = 1 / (sr * 0.02)
        for i in 0..<n {
            sejchas += (cel - sejchas) * sh; var x = a[i], y = b[i]
            for q in polki.indices { x = polki[q].shag(x, 0); y = polki[q].shag(y, 2) }
            if okraska > 0 { x = x * (1 - okraska) + tanh(x * 1.6) * okraska; y = y * (1 - okraska) + tanh(y * 1.6) * okraska }
            a[i] = max(-0.98, min(0.98, x * sejchas)); b[i] = max(-0.98, min(0.98, y * sejchas))
        }
    }
}

/// Два перехвата: Клод и остальное; третий только меряет силу голоса Клода — для рта.
final class Mikser {
    var klod = 1.0, ostalnoe = 1.0, golos = Usilenie.Golos.obychnyj
    private(set) var mozhno = false, beda = ""
    private let och = DispatchQueue(label: "mikser", qos: .userInitiated)
    private final class Kanal { let p = Perehvat(); var c: Usilenie?, g = Usilenie.Golos.obychnyj, takt: UInt64 = 0, kogda = 0.0, sboev = 0, podozhdat = 0.0, znakomye = Set<AudioObjectID>() }
    private let kk = Kanal(), ko = Kanal(), km = Kanal()
    private var zanyat = false, slyshnoKogda = 0.0

    /// Раз в такт пульта. razgovor — нужен ли рту голос Клода.
    func takt(razgovor: Bool) {
        guard !zanyat, !NEVIDIMO else { return }; zanyat = true; let k = klod, o = ostalnoe, g = golos
        och.async { [self] in
            let da = Razreshenie.est() == 0, kNado = da && (k < 0.995 || g != .obychnyj)
            vedi(kk, nado: kNado, klod: true, g, k, merit: false); vedi(ko, nado: da && o < 0.995, klod: false, .obychnyj, o, merit: false); vedi(km, nado: da && razgovor && !kNado, klod: true, .obychnyj, 1, merit: true)
            let b = [kk, ko].contains { $0.podozhdat > CACurrentMediaTime() } ? "Отдельная громкость не включилась, звук идёт обычный" : ""
            DispatchQueue.main.async { self.zanyat = false; self.mozhno = da; self.beda = b }
        }
    }
    private func vedi(_ x: Kanal, nado: Bool, klod: Bool, _ g: Usilenie.Golos, _ v: Double, merit: Bool) {
        let t = CACurrentMediaTime()
        guard nado, t > x.podozhdat, let c = cel(x, klod: klod) else { if x.p.idet { x.p.snjat() }; x.c = nil; return }
        if let p = x.p.potok { if p.takt != x.takt { x.takt = p.takt; x.kogda = t } else if t - x.kogda > 3.5 || p.chuzhih > 8 { x.p.snjat(); x.sboev += 1; x.podozhdat = t + Double(min(300, 10 << min(5, x.sboev))); return } }   // звук встал — сразу обычный
        if x.p.idet, x.p.cel == c, x.g == g { x.c?.gromko(v); return }
        do { let u = Usilenie(c.sr, g).nastroen(v); try x.p.vkl(c, u, nol: merit); x.c = u; x.g = g; x.takt = 0; x.kogda = t } catch { x.p.snjat(); x.sboev += 1; x.podozhdat = t + Double(min(300, 10 << min(5, x.sboev))); fputs("микшер: \(error)\n", stderr) }
    }
    private func cel(_ x: Kanal, klod: Bool) -> Cel? {
        var nashi = [AudioObjectID](), zvuchit: AudioObjectID?, vse = Set<AudioObjectID>()
        for p in spisok(SISTEMA, kAudioHardwarePropertyProcessObjectList) {
            guard svojstvo(p, kAudioProcessPropertyPID, pid_t(0)) != getpid() else { continue }; vse.insert(p)
            let b = stroka(p, kAudioProcessPropertyBundleID) ?? "", ego = b.hasPrefix(Duet.id) || b.hasPrefix(Duet.claude), igraet = svojstvo(p, kAudioProcessPropertyIsRunningOutput, UInt32(0)) == 1
            guard ego == klod, klod || igraet || x.znakomye.contains(p) else { continue }; nashi.append(p); if igraet, zvuchit == nil { zvuchit = p }
        }
        x.znakomye = klod ? [] : Set(nashi).intersection(vse)
        guard let z = zvuchit else { return nil }
        let u = (klod ? spisok(z, kAudioProcessPropertyDevices, kAudioObjectPropertyScopeOutput).first : nil) ?? svojstvo(SISTEMA, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)) ?? 0
        guard u != 0, let uid = stroka(u, kAudioDevicePropertyDeviceUID), let sr = svojstvo(u, kAudioDevicePropertyNominalSampleRate, 0.0), sr > 0 else { return nil }
        return Cel(processy: nashi.sorted(), uid: uid, sr: sr)
    }
    /// Сила голоса Клода сейчас, 0…1; nil — не слышим (нет разрешения или разговора).
    var sila: Double? { guard let p = km.p.potok ?? kk.p.potok else { return nil }; return min(1, Double(p.pik) * 2.2) }
    func snjatVse() { och.sync { [kk, ko, km].forEach { $0.p.snjat() } } }
}
private extension Usilenie { func nastroen(_ v: Double) -> Usilenie { gromko(v); sejchasZhe(); return self } }
extension Usilenie { func sejchasZhe() { sejchas = cel } }
