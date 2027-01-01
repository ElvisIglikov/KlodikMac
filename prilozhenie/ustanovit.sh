#!/bin/zsh
# Собрать Клодика из исходников и поставить на этот Мак. Нужны macOS 15, Apple Silicon и Command Line Tools (xcode-select --install).
#   ./ustanovit.sh          собрать, поставить и включить (и при каждом входе в Мак)
#   ./ustanovit.sh sobrat   только собрать: готовый Klodik.app ляжет в папку sborka рядом
#   ./ustanovit.sh status   работает ли и какое лицо
#   ./ustanovit.sh mikser   показать окно macOS «Запись системного звука» — для отдельной громкости Claude
#   ./ustanovit.sh vykl     выключить; vkl — включить снова
#   ./ustanovit.sh udalit   выключить и убрать программу в Корзину (ключ ElevenLabs — раньше, кнопкой «Убрать ключ»)
set -eu
TUT=${0:A:h}; TAM="$HOME/Library/Application Support/Klodik"; SL=local.klodik; ZH=local.klodik.zhurnal; LA="$HOME/Library/LaunchAgents"
vkl() { for s in $SL $ZH; do launchctl enable gui/$UID/$s; launchctl bootout gui/$UID/$s 2>/dev/null || true; for i in 1 2 3 4 5 6; do launchctl bootstrap gui/$UID "$LA/$s.plist" 2>/dev/null && break; sleep 0.5; done; done; }
vykl() { echo mik_vkl | nc -w 1 -U "$TAM/svjaz.sock" 2>/dev/null || true; for s in $ZH $SL; do launchctl disable gui/$UID/$s; launchctl bootout gui/$UID/$s 2>/dev/null || true; done; }   # mik_vkl: микрофон не остаётся выключенным без Клодика
status() { echo '?' | nc -w 2 -U "$TAM/svjaz.sock" 2>/dev/null || echo "Клодик не запущен"; }
vkorzinu() { [[ ! -e $1 ]] || mv "$1" "$HOME/.Trash/${1:t} $(date +%Y-%m-%d-%H%M%S)"; }
svoj() { [[ ! -d "$TAM/Klodik.app" || $(plutil -extract CFBundleIdentifier raw "$TAM/Klodik.app/Contents/Info.plist" 2>/dev/null) = $SL ]] || { echo "В «$TAM» уже стоит другая сборка Клодика — её не трогаю."; exit 2; }; }
case ${1:-} in
  status) status; exit;;
  mikser) echo mikser_sprosi | nc -w 2 -U "$TAM/svjaz.sock"; exit;;   # 0 — уже можно, 1 — запрещено раньше (менять в Настройках), 2 — окно показано
  vykl) svoj; vykl; echo "выключен"; exit;;
  vkl) svoj; vkl; sleep 2; status; exit;;
  udalit) svoj; vykl; vkorzinu "$LA/$SL.plist"; vkorzinu "$LA/$ZH.plist"; vkorzinu "$TAM"; echo "убран в Корзину"; exit;;
  ''|sobrat) ;;
  *) sed -n '2,8p' $0; exit 2;;
esac
[[ ${1:-} = sobrat ]] || svoj
NOMER=$(git -C "$TUT" rev-list --count HEAD 2>/dev/null || echo 1)
SB=$(mktemp -d); APP=$SB/Klodik.app; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/shrift"
cp "$TUT"/shrift/*.ttf "$TUT/shrift/OFL.txt" "$APP/Contents/Resources/shrift/"; cp "$TUT/Klodik.icns" "$TUT/zhurnal.py" "$APP/Contents/Resources/"
swiftc -swift-version 5 -O -wmo -suppress-warnings -target arm64-apple-macos15.0 -o "$APP/Contents/MacOS/klodik" "$TUT"/*.swift "$TUT"/mikser/*.swift
swiftc -swift-version 5 -O -suppress-warnings -target arm64-apple-macos15.0 -o "$APP/Contents/MacOS/golos" "$TUT"/../golos/*.swift   # чтение ответов голосом ElevenLabs
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$SL</string><key>CFBundleName</key><string>Клодик</string><key>CFBundleDisplayName</key><string>Клодик</string>
<key>CFBundleIconFile</key><string>Klodik</string><key>CFBundleExecutable</key><string>klodik</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>2</string><key>CFBundleVersion</key><string>$NOMER</string>
<key>LSUIElement</key><true/><key>NSAudioCaptureUsageDescription</key><string>Клодик сможет менять громкость Claude отдельно от музыки и открывать рот точно под голос. Звук никуда не пишется и не уходит.</string><key>LSMinimumSystemVersion</key><string>15.0</string>
</dict></plist>
P
# Подпись своя, на этот Мак. Есть Developer ID — KLODIK_PODPIS="Developer ID Application" ./ustanovit.sh: разрешения и доступ к ключу переживут пересборку
PODPIS=${KLODIK_PODPIS:--}
codesign -f -s "$PODPIS" -i $SL.golos --timestamp=none "$APP/Contents/MacOS/golos"; codesign -f -s "$PODPIS" --timestamp=none "$APP"; codesign --verify --strict "$APP"
if [[ ${1:-} = sobrat ]]; then mkdir -p "$TUT/sborka"; vkorzinu "$TUT/sborka/Klodik.app"; mv "$APP" "$TUT/sborka/"; echo "собралось: $TUT/sborka/Klodik.app"; exit; fi
mkdir -p "$TAM" "$LA"; launchctl bootout gui/$UID/$SL 2>/dev/null || true; vkorzinu "$TAM/Klodik.app"; mv "$APP" "$TAM/"
sluzhba() {   # имя, что запускать, доводы
  local s=$1; shift; { echo '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>Label</key><string>'$s'</string><key>ProgramArguments</key><array>'
  for x in "$@"; do echo "<string>$x</string>"; done
  echo '</array><key>RunAtLoad</key><true/><key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict><key>LimitLoadToSessionType</key><string>Aqua</string></dict></plist>'; } > "$LA/$s.plist"
  plutil -lint -s "$LA/$s.plist"; }
sluzhba $SL "$TAM/Klodik.app/Contents/MacOS/klodik" "$TAM"
sluzhba $ZH /usr/bin/python3 "$TAM/Klodik.app/Contents/Resources/zhurnal.py"
vkl; sleep 3; status
