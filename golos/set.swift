// Связь с ElevenLabs: список голосов, остаток на счету, текст → звук потоком. Звук только в памяти.
import Foundation

final class Eleven: NSObject, URLSessionDataDelegate {
    static let MODEL = "eleven_v4_turbo", CHASTOTA = 24_000.0
    /// Только голоса, которые сделал сам ElevenLabs или придумала программа. Клоны (cloned, professional) — голоса живых людей, их не берём.
    static let MOZHNO: Set<String> = ["premade", "generated"]
    #if PROBA
    static let adres: String = { let a = ProcessInfo.processInfo.environment["KLODIK_PROBA_ADRES"] ?? ""; precondition(a.hasPrefix("http://127.0.0.1:"), "пробная сборка ходит только на этот Мак"); return a }()
    #else
    static let adres = "https://api.elevenlabs.io"
    #endif
    private let klyuch: String, o = OperationQueue(); private var s: URLSession!
    private var kod = 0, kred = 0, telo = Data(), ost = Data(), oshibka: Error?, bajt = 0, zvuk: (([Float]) -> Void)?, gotovo = DispatchSemaphore(value: 0)
    private let z = NSLock(); private var zadacha: URLSessionDataTask?, otmenen = false
    init(_ k: String) {
        klyuch = k; super.init(); o.maxConcurrentOperationCount = 1
        let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 4; c.timeoutIntervalForResource = 90; c.waitsForConnectivity = false; c.urlCache = nil; c.httpCookieStorage = nil
        s = URLSession(configuration: c, delegate: self, delegateQueue: o)
    }
    func otmena() { z.lock(); otmenen = true; zadacha?.cancel(); z.unlock() }
    func zakroj() { s.invalidateAndCancel() }

    // Переадресацию не принимаем: ключ не должен уйти на чужой адрес.
    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest _: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive r: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let h = r as? HTTPURLResponse; kod = h?.statusCode ?? 0; kred = Int(h?.value(forHTTPHeaderField: "character-cost") ?? "") ?? 0; completionHandler(.allow)
    }
    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive d: Data) {
        guard kod == 200, let zvuk else { if telo.count < 20_000_000 { telo.append(d) }; return }
        bajt += d.count; ost.append(d); let n = ost.count / 2; guard n > 0 else { return }
        let y = ost.withUnsafeBytes { p in (0..<n).map { Float(Int16(littleEndian: p.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self))) / 32768 } }
        ost = ost.count % 2 == 1 ? Data([ost.last!]) : Data(); zvuk(y)
    }
    func urlSession(_: URLSession, task _: URLSessionTask, didCompleteWithError e: Error?) { oshibka = e; gotovo.signal() }

    private func shli(_ r: URLRequest, _ f: (([Float]) -> Void)? = nil) throws -> Data {
        kod = 0; kred = 0; telo = Data(); ost = Data(); oshibka = nil; bajt = 0; zvuk = f
        var r = r; r.setValue(klyuch, forHTTPHeaderField: "xi-api-key"); let t = s.dataTask(with: r)
        z.lock(); if otmenen { z.unlock(); throw Beda(.ostanovleno, otpravleno: false) }; zadacha = t; t.resume(); z.unlock()
        gotovo.wait(); z.lock(); zadacha = nil; let ot = otmenen; z.unlock()
        if ot { throw Beda(.ostanovleno) }
        if let e = oshibka as? URLError { throw Beda(.net_seti, otpravleno: ![.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed, .serverCertificateUntrusted, .dataNotAllowed].contains(e.code)) }
        if oshibka != nil { throw Beda(.net_seti) }
        guard kod == 200 else { throw Self.razbor(kod, telo) }
        return telo
    }
    static func razbor(_ kod: Int, _ telo: Data) -> Beda {
        let t = String(decoding: telo.prefix(4000), as: UTF8.self).lowercased()
        let v: Beda.Vid = if t.contains("quota") || t.contains("insufficient_credits") || kod == 402 { .konchilis_simvoly }
            else if t.contains("missing_permissions") || kod == 403 { .klyuchu_net_prav }
            else if kod == 401 { .klyuch_nevernyj }
            else if kod == 404 || t.contains("voice_not_found") { .golosa_net }
            else if kod == 429 { .zanyato }
            else if kod >= 500 { .sboj_servera } else { .zapros }
        return Beda(v, otpravleno: false)
    }
    private func dannye(_ put: String) throws -> [String: Any] {
        guard let j = try JSONSerialization.jsonObject(with: shli(URLRequest(url: URL(string: Self.adres + put)!))) as? [String: Any] else { throw Beda(.sboj_servera) }; return j
    }
    /// → голоса, которые можно показать, и сколько скрыто (клоны живых людей).
    func golosa() throws -> ([Golos], Int) {
        let v: [[String: Any]]
        do { guard let x = try dannye("/v1/voices")["voices"] as? [[String: Any]] else { throw Beda(.sboj_servera) }; v = x } catch let b as Beda { throw b } catch { throw Beda(.sboj_servera) }
        let g = v.compactMap { x -> Golos? in
            guard let id = x["voice_id"] as? String, !id.isEmpty, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }), let vid = x["category"] as? String, Self.MOZHNO.contains(vid) else { return nil }
            let l = x["labels"] as? [String: Any] ?? [:]
            return Golos(id: id, imya: x["name"] as? String ?? id, yazyk: l["language"] as? String ?? "", pol: l["gender"] as? String ?? "", vid: vid)
        }
        return (g, v.count - g.count)
    }
    func balans() throws -> [String: Any] {
        do {
            let j = try dannye("/v1/user/subscription"); guard let n = j["character_count"] as? Int, let p = j["character_limit"] as? Int else { throw Beda(.sboj_servera) }
            var r: [String: Any] = ["potracheno": n, "vsego": p, "ostalos": max(0, p - n)]; if let t = j["next_character_count_reset_unix"] as? Double { r["obnovitsya"] = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: t)) }; return r
        } catch let b as Beda { throw b } catch { throw Beda(.sboj_servera) }
    }
    /// Кусок текста → звук по мере прихода; → сколько кредитов списал сервер. Возвращается, когда кусок пришёл целиком.
    func ozvuch(_ t: String, _ g: Golos, _ f: @escaping ([Float]) -> Void) throws -> Int {
        var r = URLRequest(url: URL(string: Self.adres + "/v1/text-to-speech/\(g.id)/stream?output_format=pcm_24000")!); r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONSerialization.data(withJSONObject: ["text": t, "model_id": Self.MODEL])
        _ = try shli(r, f); guard bajt > 200 else { throw Beda(.sboj_servera) }; return kred
    }
}
