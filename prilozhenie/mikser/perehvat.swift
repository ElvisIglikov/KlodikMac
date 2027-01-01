// Перехват звука выбранных программ через CoreAudio Process Tap: громкость по отдельности, наружу и на диск ничего не идёт.
// Перехват звука приложения Claude и вывод обработанного на то же устройство.
// Оригинал заглушается только пока мы читаем перехват (CATapMutedWhenTapped): упала программа или снят перехват —
// macOS сама возвращает обычный звук. Микрофон не трогается: берём только поток перехвата, входы наушников отключены.
import AVFoundation
import CoreAudio

let SISTEMA = AudioObjectID(kAudioObjectSystemObject)

struct Beda: Error, CustomStringConvertible { let description: String; init(_ s: String) { description = s } }
func proverj(_ s: OSStatus, _ chto: String) throws { if s != noErr { throw Beda("\(chto): ошибка \(s)") } }

func adr(_ s: AudioObjectPropertySelector, _ o: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
    .init(mSelector: s, mScope: o, mElement: kAudioObjectPropertyElementMain)
}
func svojstvo<T>(_ o: AudioObjectID, _ s: AudioObjectPropertySelector, _ nol: T, _ ob: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> T? {
    var a = adr(s, ob), v = nol, n = UInt32(MemoryLayout<T>.size)
    return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? v : nil
}
func spisok(_ o: AudioObjectID, _ s: AudioObjectPropertySelector, _ ob: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
    var a = adr(s, ob), n: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(o, &a, 0, nil, &n) == noErr, n > 0 else { return [] }
    var r = [AudioObjectID](repeating: 0, count: Int(n) / 4)
    return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &r) == noErr ? Array(r.prefix(Int(n) / 4)) : []
}
func stroka(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> String? {
    var a = adr(s), v: Unmanaged<CFString>?, n = UInt32(MemoryLayout<CFString?>.size)
    guard AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr else { return nil }
    return v?.takeRetainedValue() as String?
}
func ustrojstvo(uid: String) -> AudioObjectID? { spisok(SISTEMA, kAudioHardwarePropertyDevices).first { stroka($0, kAudioDevicePropertyDeviceUID) == uid } }

/// Разрешение «Запись системного аудио»: 0 — есть, 1 — запрещено, 2 — ещё не спрашивали, 9 — узнать не вышло. Только смотрит.
enum Razreshenie {
    private static let lib = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_NOW)
    private static let usluga = "kTCCServiceAudioCapture" as CFString
    static func est() -> Int {
        guard let s = dlsym(lib, "TCCAccessPreflight") else { return 9 }
        return unsafeBitCast(s, to: (@convention(c) (CFString, CFDictionary?) -> Int).self)(usluga, nil)
    }
    /// Показывает штатное окно macOS; решает человек.
    static func sprosi(_ gotovo: @escaping (Bool) -> Void) {
        guard let s = dlsym(lib, "TCCAccessRequest") else { gotovo(false); return }
        unsafeBitCast(s, to: (@convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void).self)(usluga, nil, gotovo)
    }
}

/// Что слушать и куда выводить; изменилось — перехват снимается и ставится заново.
struct Cel: Equatable { var processy: [AudioObjectID]; var uid: String; var sr: Double }

/// Общая память со звуковым потоком.
final class Potok {
    let c: Usilenie
    let a = UnsafeMutablePointer<Float>.allocate(capacity: Usilenie.KADROV), b = UnsafeMutablePointer<Float>.allocate(capacity: Usilenie.KADROV)
    var nol = false                 // проверка: на устройство идут нули
    var vhod: [Float]? = nil, mesto = 0 // проверка: вместо перехвата — запись
    var takt: UInt64 = 0, vremja: UInt64 = 0, kadrov = 0, chuzhih = 0, mono = false      // chuzhih — сколько раз вход пришёл не той длины, что выход
    var maxRabota: UInt64 = 0, raznica: Int64 = 0, pik: Float = 0
    var shchelchki: UnsafeMutablePointer<UInt64>? = nil, shchelchkov = 0, poslednij: UInt64 = 0   // проверка задержки
    init(_ c: Usilenie) { self.c = c }
    deinit { a.deallocate(); b.deallocate(); shchelchki?.deallocate() }
}

private var tb: mach_timebase_info_data_t = { var t = mach_timebase_info_data_t(); mach_timebase_info(&t); return t }()
func ms(_ t: UInt64) -> Double { Double(t) * Double(tb.numer) / Double(tb.denom) / 1e6 }
func tiki(_ m: Double) -> UInt64 { UInt64(m * 1e6 * Double(tb.denom) / Double(tb.numer)) }

private let ioproc: AudioDeviceIOProc = { _, _, vh, vhT, vyh, vyhT, ref in
    let p = Unmanaged<Potok>.fromOpaque(ref!).takeUnretainedValue(), t0 = mach_absolute_time()
    let o = UnsafeMutableAudioBufferListPointer(vyh), i = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: vh))
    for x in o { memset(x.mData, 0, Int(x.mDataByteSize)) }
    guard let o0 = o.first, o0.mNumberChannels > 0 else { return noErr }
    let n = min(Int(o0.mDataByteSize) / 4 / Int(o0.mNumberChannels), Usilenie.KADROV)
    p.mono = o0.mNumberChannels == 1 && o.count == 1
    if p.vhod != nil {
        let k = p.vhod!.count
        for q in 0..<n { let v = p.vhod![(p.mesto + q) % k]; p.a[q] = v; p.b[q] = v }
        p.mesto = (p.mesto + n) % k
    } else if let s = i.last, let d = s.mData?.assumingMemoryBound(to: Float.self), s.mNumberChannels > 0 {   // поток перехвата — последний
        let k = Int(s.mNumberChannels), est = Int(s.mDataByteSize) / 4 / k, m = min(n, est), pr = k > 1 ? 1 : 0
        if est != Int(o0.mDataByteSize) / 4 / Int(o0.mNumberChannels) { p.chuzhih += 1 }
        for q in 0..<m { p.a[q] = d[q * k]; p.b[q] = d[q * k + pr] }
        for q in m..<max(m, n) { p.a[q] = 0; p.b[q] = 0 }
    } else { memset(p.a, 0, n * 4); memset(p.b, 0, n * 4) }
    p.c.rabota(p.a, p.b, n)
    let h = vyhT.pointee.mHostTime
    if let s = p.shchelchki {
        for q in 0..<n where abs(p.a[q]) > 0.0008 {
            let t = h + tiki(Double(q) / Double(p.c.sr) * 1000)
            if t > p.poslednij + tiki(200), p.shchelchkov < 64 { s[p.shchelchkov] = t; p.shchelchkov += 1; p.poslednij = t }
        }
    }
    var pik: Float = 0; for q in 0..<n { pik = max(pik, abs(p.a[q])) }; p.pik = max(p.pik * 0.93, pik)
    if !p.nol {
        if o0.mNumberChannels > 1 {
            let d = o0.mData!.assumingMemoryBound(to: Float.self), k = Int(o0.mNumberChannels)
            for q in 0..<n { d[q * k] = p.a[q]; d[q * k + 1] = p.b[q] }
        } else if o.count > 1, o[1].mNumberChannels == 1 {
            memcpy(o0.mData!, p.a, n * 4); memcpy(o[1].mData!, p.b, n * 4)
        } else {
            let d = o0.mData!.assumingMemoryBound(to: Float.self); for q in 0..<n { d[q] = 0.5 * (p.a[q] + p.b[q]) }
        }
    }
    if vhT.pointee.mFlags.contains(.hostTimeValid) { p.raznica = Int64(bitPattern: h &- vhT.pointee.mHostTime) }
    p.kadrov = n; p.vremja = t0; p.takt &+= 1
    if p.takt > 20 { p.maxRabota = max(p.maxRabota, mach_absolute_time() - t0) }
    return noErr
}

final class Perehvat {
    private(set) var potok: Potok?, cel: Cel?
    private var tap = AudioObjectID(0), agr = AudioObjectID(0), proc: AudioDeviceIOProcID?
    var idet: Bool { proc != nil }

    /// zapis — проверка без перехвата; nol — на устройство только нули.
    func vkl(_ c: Cel, _ cep: Usilenie, zapis: [Float]? = nil, nol: Bool = false, shchelchki: Bool = false) throws {
        snjat()
        do {
            var opis: [String: Any] = [
                kAudioAggregateDeviceNameKey: "Клодик", kAudioAggregateDeviceUIDKey: "local.klodik.mikser." + UUID().uuidString,
                kAudioAggregateDeviceMainSubDeviceKey: c.uid, kAudioAggregateDeviceIsPrivateKey: true, kAudioAggregateDeviceIsStackedKey: false,
                kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: c.uid]],
            ]
            if zapis == nil {
                guard Razreshenie.est() == 0 else { throw Beda("нет разрешения на запись системного звука") }   // иначе вышла бы тишина
                let d = CATapDescription(stereoMixdownOfProcesses: c.processy)
                d.name = "Клодик"; d.isPrivate = true; d.muteBehavior = nol ? .unmuted : .mutedWhenTapped   // только меряем силу — обычный звук не трогаем
                try proverj(AudioHardwareCreateProcessTap(d, &tap), "перехват")
                opis[kAudioAggregateDeviceTapListKey] = [[kAudioSubTapUIDKey: d.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]
                opis[kAudioAggregateDeviceTapAutoStartKey] = false
            }
            try proverj(AudioHardwareCreateAggregateDevice(opis as CFDictionary, &agr), "составное устройство")
            // составное устройство собирается не мгновенно
            var zhdu = 0; while spisok(agr, kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput).isEmpty && zhdu < 50 { usleep(10_000); zhdu += 1 }
            var a = adr(kAudioDevicePropertyBufferFrameSize), n = UInt32(c.sr <= 32000 ? 128 : 256)   // около 5 мс; только для этой программы, не для Мака
            if let r = svojstvo(agr, kAudioDevicePropertyBufferFrameSizeRange, AudioValueRange()) { n = UInt32(max(r.mMinimum, min(r.mMaximum, Double(n)))) }
            AudioObjectSetPropertyData(agr, &a, 0, nil, 4, &n)
            let sr = svojstvo(agr, kAudioDevicePropertyNominalSampleRate, 0.0) ?? 0
            guard abs(sr - Double(cep.sr)) < 1 else { throw Beda("частота устройства \(sr), ждали \(cep.sr)") }
            var vhody = spisok(agr, kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput)
            if zapis == nil {
                // Поток перехвата появляется с опозданием: ждём до полусекунды. Частоту в его описании не сверяем: пока включён микрофон наушников,
                // там стоит 48000, а отсчёты приходят уже на частоте устройства (замер: 24000, тон 1 кГц — ровно 24 отсчёта).
                // Настоящее расхождение видно по длине блоков (chuzhih) — тогда служба снимает перехват, и звук идёт обычным.
                var f: AudioStreamBasicDescription?
                func goden() -> Bool { guard let f else { return false }; return f.mFormatID == kAudioFormatLinearPCM && f.mFormatFlags & kAudioFormatFlagIsFloat != 0 && f.mChannelsPerFrame > 0 }
                for popytka in 0..<50 {
                    if popytka > 0 { usleep(10_000); vhody = spisok(agr, kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput) }
                    f = vhody.last.flatMap { svojstvo($0, kAudioStreamPropertyVirtualFormat, AudioStreamBasicDescription()) }; if goden() { break }
                }
                guard goden() else { throw Beda("непонятный формат перехвата: потоков \(vhody.count), частота \(f?.mSampleRate ?? 0), каналов \(f?.mChannelsPerFrame ?? 0)") }
            }
            let p = Potok(cep); p.nol = nol; p.vhod = zapis
            if shchelchki { p.shchelchki = .allocate(capacity: 64) }
            potok = p
            try proverj(AudioDeviceCreateIOProcID(agr, ioproc, Unmanaged.passUnretained(p).toOpaque(), &proc), "звуковой поток")
            try otkljuchiVhody(vhody.count, krome: zapis == nil ? vhody.count - 1 : -1)
            try proverj(AudioDeviceStart(agr, proc), "запуск")
            cel = c
        } catch { snjat(); throw error }
    }

    /// Микрофон наушников, если он в том же устройстве, не включать.
    private func otkljuchiVhody(_ skolko: Int, krome: Int) throws {
        guard skolko > 0, let proc else { return }
        let razmer = MemoryLayout<AudioHardwareIOProcStreamUsage>.size + 4 * max(0, skolko - 1)
        let m = UnsafeMutableRawPointer.allocate(byteCount: razmer, alignment: 8); defer { m.deallocate() }
        let u = m.bindMemory(to: AudioHardwareIOProcStreamUsage.self, capacity: 1)
        u.pointee.mIOProc = unsafeBitCast(proc, to: UnsafeMutableRawPointer.self); u.pointee.mNumberStreams = UInt32(skolko)
        let f = (m + MemoryLayout<AudioHardwareIOProcStreamUsage>.offset(of: \.mStreamIsOn)!).assumingMemoryBound(to: UInt32.self)
        for i in 0..<skolko { f[i] = i == krome ? 1 : 0 }
        var a = adr(kAudioDevicePropertyIOProcStreamUsage, kAudioObjectPropertyScopeInput)
        let s = AudioObjectSetPropertyData(agr, &a, 0, nil, UInt32(razmer), m)
        if s != noErr && skolko > (krome < 0 ? 0 : 1) { throw Beda("не смог отключить микрофонный вход: \(s)") }
    }

    /// Обычный звук возвращается сразу.
    func snjat() {
        if let proc { AudioDeviceStop(agr, proc); AudioDeviceDestroyIOProcID(agr, proc) }
        proc = nil
        if agr != 0 { AudioHardwareDestroyAggregateDevice(agr); agr = 0 }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap); tap = 0 }
        potok = nil; cel = nil
    }
}
