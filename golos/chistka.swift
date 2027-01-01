// Что уходит в ElevenLabs: только слова ответа Claude. Код, ссылки, пути, почта, телефоны, пароли и ключи вырезаются здесь, до отправки.
import Foundation

enum Chistka {
    static let DLINA = 3000, KUSOK = 500
    private static let zameny: [(String, String)] = [
        (#"(?s)```.*?(```|\z)"#, " "), (#"(?m)^\s*\|?[\s:|-]*-{3,}[\s:|-]*$"#, " "),
        (#"!?\[([^\]]*)\]\([^)]*\)"#, "$1"), (#"(?i)\b(?:https?|ftp|file|claude)://\S+|\bwww\.\S+"#, "ссылка"),
        (#"[\w.+-]+@[\w-]+(?:\.[\w-]+)+"#, "почта"),
        (#"(?i)(парол[а-яё]*|password|passwd|token|токен[а-яё]*|ключ[а-яё]*|api[_ -]?key|secret|секрет[а-яё]*|пин(?:-?код)?[а-яё]*|код[а-яё]*)(\s*[:=]\s*|\s+[—–-]\s+|\s+(?=\S*\d))[`"'«]*[^\s`"'«»]+"#, "$1 скрыт"),
        (#"(?<![\w/])(?:~|\.{1,2})?/(?:[^\s/`"'«»,;]+/)*[^\s`"'«»,;]+"#, "файл"), (#"\b[\w.-]+(?:/[\w.-]+){2,}"#, "файл"),
        (#"(?<!\d)(?!\d{1,2}\.\d{1,2}\.\d{4}\b|\d{4}-\d{2}-\d{2}\b)(?:\+?\d[\s().-]*){10,}"#, "номер скрыт "),
        (#"\b(?=[A-Za-z_-]*\d)(?=[\d_-]*[A-Za-z])[A-Za-z0-9_-]{16,}\b"#, "ключ скрыт"),
        (#"(?m)^\s*(?:#{1,6}|[-*•>]|\d+\.)\s+"#, ""), (#"[*`|#>]|__|~~"#, " "), (#"<[^<>]{1,80}>"#, " "), (#"\s+"#, " "), (#" ([.,!?;:…])"#, "$1")]
    static func ubrat(_ s: String) -> String {
        zameny.reduce(s) { x, z in try! NSRegularExpression(pattern: z.0).stringByReplacingMatches(in: x, range: NSRange(x.startIndex..., in: x), withTemplate: z.1) }.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// По предложениям, до 500 знаков: перебили на середине — остаток не отправлен и не оплачен.
    static func kuski(_ s: String) -> [String] {
        var r = [String](), t = ""
        func dobav(_ x: String) { if !t.isEmpty, t.count + x.count > KUSOK { r.append(t); t = "" }; t += x }
        s.enumerateSubstrings(in: s.startIndex..., options: .bySentences) { _, _, polnyj, _ in
            var x = String(s[polnyj])
            while x.count > KUSOK { let k = x.prefix(KUSOK), i = k.lastIndex(of: " ").map { x.index(after: $0) } ?? k.endIndex; dobav(String(x[..<i])); x = String(x[i...]) }
            dobav(x)
        }
        if !t.isEmpty { r.append(t) }
        return r.map { $0.trimmingCharacters(in: .whitespaces) }.filter { x in x.contains { $0.isLetter || $0.isNumber } }
    }
}
