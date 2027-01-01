// Проигрыватель: принимает звук кусками и сразу играет. На диск ничего, микрофон не открывается. Скорость меняется здесь, символов это не стоит.
import AVFoundation

protocol Vyvod: AnyObject { func dobav(_ x: [Float]) throws; func zhdet() -> Double; func dozhdis() throws; func stop() }

final class Proigr: Vyvod {
    private let e = AVAudioEngine(), n = AVAudioPlayerNode(), t = AVAudioUnitTimePitch(), f = AVAudioFormat(standardFormatWithSampleRate: Eleven.CHASTOTA, channels: 1)!
    private let z = NSLock(), skorost: Double; private var polozheno = 0, sygrano = 0, stoj = false, idet = false, zhurnal: NSObjectProtocol?
    init(skorost: Double, gromkost: Float = 1) throws {
        self.skorost = skorost; e.attach(n)
        if skorost == 1 { e.connect(n, to: e.mainMixerNode, format: f) } else { t.rate = Float(skorost); e.attach(t); e.connect(n, to: t, format: f); e.connect(t, to: e.mainMixerNode, format: f) }
        e.mainMixerNode.outputVolume = gromkost
        do { try e.start() } catch { throw Beda(.zvuk) }
        // сменили наушники на ходу — движок встаёт, поднимаем его на новом устройстве
        zhurnal = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: e, queue: nil) { [weak self] _ in
            DispatchQueue.global().async { guard let self else { return }; self.z.lock(); let s = self.stoj, i = self.idet; self.z.unlock(); if !s { try? self.e.start(); if i, self.e.isRunning { self.n.play() } } }
        }
    }
    func dobav(_ x: [Float]) throws { var i = 0; while i < x.count { let j = min(i + 6000, x.count); try kusochek(Array(x[i..<j])); i = j } }       // по 0,25 с: виден ход
    private func kusochek(_ x: [Float]) throws {
        guard let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(x.count)) else { throw Beda(.zvuk) }
        b.frameLength = b.frameCapacity; x.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: x.count) }
        z.lock(); if stoj { z.unlock(); return }; polozheno += x.count; let pora = !idet && Double(polozheno) > 0.15 * Eleven.CHASTOTA; if pora { idet = true }; z.unlock()
        n.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in if let self { self.z.lock(); self.sygrano += x.count; self.z.unlock() } }
        if pora { guard e.isRunning else { throw Beda(.zvuk) }; n.play() }
    }
    func zhdet() -> Double { z.lock(); defer { z.unlock() }; return Double(polozheno - sygrano) / Eleven.CHASTOTA / skorost }
    func dozhdis() throws {
        z.lock(); let nado = !idet && polozheno > 0 && !stoj; if nado { idet = true }; z.unlock(); if nado { guard e.isRunning else { throw Beda(.zvuk) }; n.play() }
        var bylo = -1.0, kogda = Date()
        while true {
            z.lock(); let s = stoj; z.unlock(); let o = zhdet(); if s || o <= 0 { return }
            if o != bylo { bylo = o; kogda = Date() } else if Date().timeIntervalSince(kogda) > 6 { throw Beda(.zvuk) }
            usleep(20_000)
        }
    }
    func stop() { z.lock(); stoj = true; z.unlock(); n.stop(); e.stop(); if let zhurnal { NotificationCenter.default.removeObserver(zhurnal) } }
}

#if PROBA
/// Тихий приёмник для тестов: считает звук вместо проигрывания.
final class Tiho: Vyvod { private(set) var n = 0; func dobav(_ x: [Float]) { n += x.count }; func zhdet() -> Double { 0 }; func dozhdis() {}; func stop() {} }
#endif
