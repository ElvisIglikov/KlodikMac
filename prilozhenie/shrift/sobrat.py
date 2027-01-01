#!/usr/bin/env python3
"""Nunito для Клодика: из полного переменного Nunito.ttf (wght 200–1000) — по файлу на толщину.
Запуск: sobrat.py ПУТЬ/Nunito.ttf. Нужен fonttools. Файлы уже собраны и лежат рядом; запускать, только если меняется набор толщин.
Веб-куски шрифта не годятся: кириллица и латиница там только от 700, а казахские буквы — любые, и слово выходит разной толщины."""
import sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

NUZHNO = 'АЯаяЁёЙйрЩӘәҒғҚқҢңӨөҰұҮүҺһІіAZazgj09«»„“”‘’—–…№₸·×•→−.,!?:;()/%+'
for ves, imya in ((600, 'SemiBold'), (700, 'Bold'), (800, 'ExtraBold'), (900, 'Black')):
    f = TTFont(sys.argv[1]); assert (f['fvar'].axes[0].minValue, f['fvar'].axes[0].maxValue) == (200, 1000); f = instantiateVariableFont(f, {'wght': ves})
    ps = f'KlodikNunito-{imya}'; n = f['name']; n.names = [x for x in n.names if x.nameID in (0, 5, 13, 14)]
    if 'STAT' in f: del f['STAT']
    for i, s in {1: f'Klodik Nunito {imya}', 2: 'Regular', 3: ps, 4: f'Klodik Nunito {imya}', 6: ps, 16: 'Klodik Nunito', 17: imya}.items(): n.setName(s, i, 3, 1, 0x409)
    em, est, gl = f['head'].unitsPerEm, f.getBestCmap(), f['glyf']; f['OS/2'].usWeightClass = ves
    # Высота строки — как у системного шрифта (0,967 и 0,211): у Nunito она на 15 % больше, и слова съезжали бы в готовых рамках
    for t, a, b in (('hhea', 'ascent', 'descent'), ('OS/2', 'sTypoAscender', 'sTypoDescender')): setattr(f[t], a, round(.967 * em)); setattr(f[t], b, -round(.211 * em))
    f['hhea'].lineGap = f['OS/2'].sTypoLineGap = 0; f['OS/2'].usWinAscent = round(.967 * em); f['OS/2'].usWinDescent = round(.211 * em)
    f.save(Path(__file__).parent / f'{ps}.ttf'); b = [gl[est[ord(c)]] for c in NUZHNO if ord(c) in est]
    print(ps, len(est), 'букв; нет:', ''.join(c for c in NUZHNO if ord(c) not in est) or 'всё есть', '; верх и низ', max(x.yMax for x in b), min(x.yMin for x in b), 'из', em, '; ширины цифр', {f['hmtx'][est[ord(c)]][0] for c in '0123456789'})
