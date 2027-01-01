#!/bin/zsh
# sobrat.sh — собрать sborka/golos; sobrat.sh proba — sborka/golos-proba для тестов: ходит только на 127.0.0.1, связку владельца не трогает.
set -e; cd "${0:A:h}"; mkdir -p sborka; I=golos; D=(); [[ "$1" == proba ]] && { I=golos-proba; D=(-D PROBA); }
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 "${D[@]}" *.swift -o "sborka/$I.nov"
codesign -f -s - -i local.klodik.golos "sborka/$I.nov" 2>/dev/null
mv "sborka/$I.nov" "sborka/$I"; echo "${PWD}/sborka/$I"
