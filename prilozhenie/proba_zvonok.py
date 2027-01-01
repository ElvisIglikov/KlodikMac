#!/usr/bin/env python3
"""Подставная команда звонка для test_kanal.py: те же слова и ответы, что у настоящей, но Claude не трогает. Состояние — PROBA_PAPKA/zv.json, слова — slova.json, что просили — zhurnal.txt."""
import json, os, sys, time
P = os.environ['PROBA_PAPKA']; F = P + '/zv.json'; a = sys.argv[1:]
def chti(f, x):
    try:
        with open(P + '/' + f) as h: return json.load(h)
    except (OSError, ValueError): return x
def pishi(d):
    with open(F + '.n', 'w') as h: json.dump(d, h)
    os.replace(F + '.n', F)
with open(P + '/zhurnal.txt', 'a') as h: h.write(' '.join(a) + '\n')
s = chti('zv.json', {}); k = a[0]
if s.get('beda') and k != 'razgovor': print(json.dumps({'ok': False, 'zvonok': None, 'mikrofon': None, 'oshibka': s['beda']}, ensure_ascii=False)); sys.exit(1)
if k == 'razgovor':
    if s.get('net_slov'): print(json.dumps({'ok': False, 'oshibka': 'Здесь ещё нет выключателя голоса и слов звонка.'}, ensure_ascii=False)); sys.exit(1)
    m = int(a[3]) if len(a) > 3 else 0; do = time.time() + 1.5; l = chti('slova.json', [])
    while len(l) <= m and len(a) > 3 and time.time() < do: time.sleep(0.05); l = chti('slova.json', [])
    print(json.dumps({'ok': True, 'mesto': len(l), 'repliki': [{'id': f'r{i}', 'kto': x[0], 't': 1000 * i, 'tekst': x[1]} for i, x in enumerate(l) if i >= m]}, ensure_ascii=False)); sys.exit(0)
if k == 'nachat' and s.get('otkaz'): time.sleep(s.get('medlenno', 0.2)); print(json.dumps({'ok': False, 'zvonok': False, 'mikrofon': False, 'chat': '', 'sposob': '', 'oshibka': s['otkaz']}, ensure_ascii=False)); sys.exit(1)
if k == 'nachat' and s.get('pozdno'): time.sleep(s.get('medlenno', 0.2)); print(json.dumps({'ok': False, 'zvonok': None, 'mikrofon': None, 'oshibka': s['pozdno']}, ensure_ascii=False)); sys.exit(1)   # сам не знает, чем кончилось
if k == 'nachat': time.sleep(s.get('medlenno', 0.2)); s.update(zvonok=True, mikrofon=True, golos=True, chat=a[1] if len(a) > 1 else 'session_glavnyj', nachalo=time.time())
elif k == 'prervat': s.update(zvonok=False)
elif k == 'mikrofon': s['mikrofon'] = a[1] == 'vkl'
elif k == 'golos': s['golos'] = a[1] == 'vkl'
if k != 'sostoyanie': pishi(s)
z = s.get('zvonok', False)
o = {'ok': True, 'zvonok': z, 'mikrofon': s.get('mikrofon', False) if z else False, 'chat': s.get('chat', '') if z else '', 'oshibka': '', 'golos': s.get('golos', True) if z else None, 'idet': int(time.time() - s.get('nachalo', time.time())) if z else None}
if z and s.get('most'): o['most'] = s['most']
print(json.dumps(o, ensure_ascii=False))
