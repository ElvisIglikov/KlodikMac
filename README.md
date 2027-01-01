<p align="center"><img src="prilozhenie/klodik.png" width="180" alt="Клодик / Klodik"></p>

# Клодик

Маленький помощник поверх окон Мака. Видно, чем занят Claude Code, — не нужно держать окно с чатом перед глазами.

<p align="center"><img src="prilozhenie/klodik-lica.png" width="760" alt="Пять лиц Клодика"><br>думает · читает · пишет код · закончил · спит</p>

[English below](#klodik-in-english)

> **Любительский проект, не связан с Anthropic.** Персонаж — их: это маскот Claude, здесь он нарисован кодом заново. Claude — товарный знак Anthropic. Если правообладатель попросит, персонаж будет заменён.

## Что делает

- **Показывает, чем занят Claude Code:** думает, читает, пишет код, закончил, спит.
- **Показывает последний ответ** коротко, рядом с собой, на шесть секунд.
- **Берёт файлы.** Бросьте файл на Клодика — он скопирует его и откроет окно Claude. Останется нажать ⌘V.
- **Читает начало ответа вслух** голосом ElevenLabs. По желанию, со своим ключом.
- **Следит глазами за курсором,** когда тот рядом.
- **Меняет громкость Мака,** а с разрешения macOS — громкость Claude отдельно от музыки.

Щёлкните по Клодику — откроются настройки. Тащите мышью — переставите.

<p align="center"><img src="prilozhenie/klodik-okno.png" width="560" alt="Окно настроек Клодика"></p>

## Как поставить

Нужны macOS 15 или новее, Мак с Apple Silicon и инструменты Apple: `xcode-select --install`.

```sh
git clone https://github.com/ElvisIglikov/KlodikMac.git
cd KlodikMac/prilozhenie
./ustanovit.sh
```

Программа соберётся на вашем Маке. Выключить — `./ustanovit.sh vykl`, убрать — `./ustanovit.sh udalit`.

## Какой ключ нужен

Без ключа работает всё, кроме чтения вслух. Для него нужен **ваш** ключ [ElevenLabs](https://elevenlabs.io): «Звук» → «Голос» → «Указать свой ключ». Ключ хранится в связке ключей macOS. За голос платите вы, по тарифу ElevenLabs. В программе есть предел: сначала 30 000 знаков в месяц.

## Чего не делает

- Не просит «Универсальный доступ».
- Не слушает микрофон, не снимает экран. Если вы разрешите отдельную громкость, звук Claude проходит через программу, но нигде не записывается.
- Не пишет в чат и ничего не отправляет за вас.
- Не звонит Claude сам: для этого нужна [отдельная команда](prilozhenie/ZVONOK.md), её здесь нет.
- Не отправляет ваши чаты. Журналы Claude Code читаются только на вашем Маке. В ElevenLabs уходит текст ответа — и только когда вы нажали «Прочитать ответ». Код, ссылки, почту и пароли программа старается вырезать, имена людей — не умеет.

## Для разработчиков

Код на Swift и Python, без сторонних библиотек. `prilozhenie/` — Клодик, `golos/` — чтение вслух ([устройство](golos/STYK.md)).
`./ustanovit.sh sobrat` только собирает: программа ляжет в `sborka/Klodik.app`.
Тесты: `python3 prilozhenie/test_kanal.py`, так же остальные `test_*.py`; для `golos/test_golos.py` сначала `golos/sobrat.sh proba`. Настоящий Claude и ElevenLabs в тестах не участвуют. `test_vlozhenie.py` нужен «Универсальный доступ» для Терминала.
Громкость по отдельности просит разрешение через закрытую часть macOS, поэтому в App Store программа в таком виде не пройдёт.

## Лицензия

Код — [MIT](LICENSE). Шрифт — Nunito, [OFL 1.1](prilozhenie/shrift/OFL.txt). **Персонаж под MIT не подпадает:** он принадлежит Anthropic, подробности — в [NOTICE](NOTICE.md). Делаете свою программу — нарисуйте своего: облик собран в `figura.swift`, `scenki.swift` и `plastika.swift`.

Клодик не связан с Anthropic и ElevenLabs и не одобрен ими.

---

# Klodik in English

> **A hobby project, not affiliated with Anthropic.** The character is theirs: it is the Claude mascot, redrawn here in code. Claude is a trademark of Anthropic. If the rights holder asks, the character will be replaced.

A small companion that floats above your Mac windows and shows what Claude Code is doing, so you don't have to keep the chat in sight. The interface is in Russian.

The faces above, left to right: thinking, reading, coding, done, asleep.

## What it does

- **Shows what Claude Code is up to:** thinking, reading, coding, done, asleep.
- **Shows the latest answer** in brief next to itself for six seconds.
- **Takes files.** Drop a file on Klodik: it copies the file and brings Claude to the front. You press ⌘V.
- **Reads the start of an answer aloud** with an ElevenLabs voice. Optional, with your own key.
- **Follows the cursor with its eyes** when it is nearby.
- **Changes the Mac volume** and, if macOS allows it, Claude's volume separately from music.

Click Klodik for settings, drag it to move it.

## Install

You need macOS 15 or later, an Apple Silicon Mac and Apple's command line tools: `xcode-select --install`.

```sh
git clone https://github.com/ElvisIglikov/KlodikMac.git
cd KlodikMac/prilozhenie
./ustanovit.sh
```

It builds on your Mac. Turn it off with `./ustanovit.sh vykl`, remove it with `./ustanovit.sh udalit`.

## Which key you need

Everything except reading aloud works without a key. For that you need **your own** [ElevenLabs](https://elevenlabs.io) key: “Звук” (Sound) → “Голос” (Voice) → “Указать свой ключ” (Enter your key). It is stored in the macOS Keychain. You pay ElevenLabs for the voice; the app starts with a limit of 30,000 characters a month.

## What it does not do

- It does not ask for Accessibility access.
- It does not listen to the microphone or record the screen. If you allow separate volume, Claude's sound passes through the app but is never recorded.
- It does not write in the chat or send anything for you.
- It does not call Claude by itself: that needs a [separate command](prilozhenie/ZVONOK.md), which is not included.
- It does not upload your chats. Claude Code logs are read only on your Mac. ElevenLabs receives the answer text only when you press “Прочитать ответ” (Read answer). The app tries to strip code, links, emails and passwords; it cannot recognise people's names.

Per-app volume asks for permission through a private macOS API, so this version would not pass App Store review.

## For developers

Swift and Python, no third-party libraries. `prilozhenie/` is the app, `golos/` is reading aloud. Names and comments in the code are in Russian. `./ustanovit.sh sobrat` builds `sborka/Klodik.app` without installing it. Tests: `python3 prilozhenie/test_kanal.py`, same for the other `test_*.py`; their windows stay invisible.

## License

The code is [MIT](LICENSE). The font is Nunito, [OFL 1.1](prilozhenie/shrift/OFL.txt). **The character is not covered by the MIT license:** it belongs to Anthropic, see [NOTICE](NOTICE.md). If you build your own app, draw your own character: it lives in `figura.swift`, `scenki.swift` and `plastika.swift`.

Klodik is not affiliated with or endorsed by Anthropic or ElevenLabs.
