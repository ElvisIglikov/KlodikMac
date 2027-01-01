// Отказы одним списком: код для пульта, слова для человека. Ответ сервера дословно никуда не печатается.
import Foundation

struct Beda: Error {
    enum Vid: String {
        case net_klyucha, klyuch_nevernyj, klyuchu_net_prav, svyazka, konchilis_simvoly, net_seti, sboj_servera, zanyato, golosa_net, predel, dlinno, pusto, uzhe_govorit, ostanovleno, zvuk, zapis, otmena, vvod, rodnoj, zapros
    }
    let vid: Vid; var otpravleno = true      // false — до сервера точно не дошло или он отказал: символы возвращаются в счёт
    init(_ v: Vid, otpravleno: Bool = true) { vid = v; self.otpravleno = otpravleno }
    /// Беда всего счёта: чинить её должен человек, поэтому выбор возвращается к родному голосу.
    var nadolgo: Bool { [.net_klyucha, .klyuch_nevernyj, .klyuchu_net_prav, .konchilis_simvoly, .predel].contains(vid) }
    var slova: String {
        switch vid {
        case .net_klyucha: "Нет ключа ElevenLabs. Нажми «Ввести ключ»."
        case .klyuch_nevernyj: "Ключ ElevenLabs не подошёл. Введи его заново."
        case .klyuchu_net_prav: "Ключу не хватает прав. В ElevenLabs разреши ему чтение голосов и озвучку текста."
        case .svyazka: "Связка ключей не дала доступ."
        case .konchilis_simvoly: "На счету ElevenLabs кончились символы. Дальше — родной голос."
        case .net_seti: "Нет связи с ElevenLabs. Этот ответ — родным голосом."
        case .sboj_servera: "ElevenLabs не справился. Этот ответ — родным голосом."
        case .zanyato: "ElevenLabs занят. Этот ответ — родным голосом."
        case .golosa_net: "Такого голоса нет в списке. Обнови список."
        case .predel: "Месячный предел символов вышел. Дальше — родной голос."
        case .dlinno: "Ответ слишком длинный для платного голоса."
        case .pusto: "Читать нечего."
        case .uzhe_govorit: "Уже говорю. Сначала останови."
        case .ostanovleno: "Остановлено."
        case .zvuk: "Звук не пошёл: проверь наушники или колонки."
        case .zapis: "Не удалось прочитать или записать настройки голоса."
        case .otmena: "Отменено, ничего не изменилось."
        case .vvod: "Непонятная команда или число."
        case .rodnoj: "Выбран родной голос."
        case .zapros: "ElevenLabs не принял запрос. Этот ответ — родным голосом."
        }
    }
}
