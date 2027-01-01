#!/usr/bin/env python3
"""Проверка «голоса» на подставном сервере (127.0.0.1): python3 test_golos.py. В ElevenLabs не ходит, связку владельца не читает, звука не слышно.
Настоящая связка проверяется своей записью Klodik.proba.N с подставным значением — она сразу удаляется; вывод звука — на нулевой громкости."""
import http.server, json, os, secrets, signal, socket, subprocess, tempfile, threading, time, unittest
TUT = os.path.dirname(os.path.abspath(__file__)); PROBA, GOTOV = (os.path.join(TUT, 'sborka', i) for i in ('golos-proba', 'golos'))
KLYUCH = 'proba' + secrets.token_hex(16); G1, G2 = 'GolosOdin1', 'GolosDva22'


class Server(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def otvet(self, kod, telo, **z):
        b = telo if isinstance(telo, bytes) else json.dumps(telo).encode()
        self.send_response(kod); self.send_header('Content-Length', str(len(b)))
        for k, v in z.items(): self.send_header(k.replace('_', '-'), v)
        self.end_headers(); self.wfile.write(b)
    def do(self):
        s = self.server; n = int(self.headers.get('Content-Length') or 0); telo = json.loads(self.rfile.read(n)) if n else None
        s.bylo.append((self.path.split('?')[0], telo))
        if self.headers.get('xi-api-key') != KLYUCH: return self.otvet(401, {'detail': {'status': 'invalid_api_key', 'message': 'Invalid API key'}})
        r = s.rezhim
        if r == 'prava': return self.otvet(401, {'detail': {'status': 'missing_permissions', 'message': 'x'}})
        if r == 'chuzhoj': return self.otvet(302, b'', Location=s.kuda)
        if r == '500': return self.otvet(500, b'oj')
        if r == '429': return self.otvet(429, {'detail': {'status': 'too_many_concurrent_requests'}})
        if self.path.startswith('/v1/voices'):
            return self.otvet(200, {'voices': [] if r == 'pusto' else [
                {'voice_id': G1, 'name': 'Первый', 'category': 'premade', 'labels': {'language': 'ru', 'gender': 'female'}}, {'voice_id': G2, 'name': 'Второй', 'category': 'generated'},
                {'voice_id': 'Klon1', 'name': 'Клон', 'category': 'cloned'}, {'voice_id': 'Klon2', 'name': 'Диктор', 'category': 'professional'}, {'voice_id': '../x', 'name': 'Кривой', 'category': 'premade'}]})
        if self.path.startswith('/v1/user/subscription'): return self.otvet(200, {'character_count': 100, 'character_limit': 1000, 'next_character_count_reset_unix': 1800000000})
        nomer = sum(p.startswith('/v1/text-to-speech') for p, _ in s.bylo)
        if r == 'kvota' or r == 'kvota2' and nomer > 1: return self.otvet(401, {'detail': {'status': 'quota_exceeded', 'message': 'x'}})
        if r == 'net_golosa': return self.otvet(404, {'detail': {'status': 'voice_not_found'}})
        if r == 'molchit': time.sleep(6); return
        zv = b'\1\0' * 12000
        if r == 'obryv':
            self.send_response(200); self.send_header('Content-Length', str(len(zv) * 4)); self.end_headers(); self.wfile.write(zv); self.wfile.flush(); self.connection.shutdown(socket.SHUT_RDWR); self.close_connection = True; return
        if r == 'dolgo':
            self.send_response(200); self.send_header('Content-Length', str(len(zv) * 40)); self.end_headers()
            try:
                for _ in range(40): self.wfile.write(zv); self.wfile.flush(); time.sleep(.2)
            except OSError: self.close_connection = True
            return
        self.otvet(200, zv, character_cost=str(len(telo['text']) // 2))
    do_GET = do_POST = do


class T(unittest.TestCase):
    def setUp(self):
        self.s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Server); self.s.daemon_threads = True; self.s.rezhim, self.s.bylo = '', []; threading.Thread(target=self.s.serve_forever, daemon=True).start()
        self.vr = tempfile.TemporaryDirectory(); self.p = os.path.join(self.vr.name, 'Голос'); self.vyvod = ''
        self.env = {'PATH': '/usr/bin:/bin', 'HOME': self.vr.name, 'KLODIK_PROBA_PAPKA': self.p, 'KLODIK_PROBA_ADRES': f'http://127.0.0.1:{self.s.server_port}'}
    def tearDown(self):
        self.s.shutdown(); self.s.server_close()
        self.assertNotIn(KLYUCH, self.vyvod)      # ключ не печатается ни в одном случае
        for f in os.listdir(self.p) if os.path.isdir(self.p) else []:
            self.assertEqual(os.stat(os.path.join(self.p, f)).st_mode & 0o77, 0, f)
            if f != 'klyuch': self.assertNotIn(KLYUCH.encode(), open(os.path.join(self.p, f), 'rb').read(), f)
        self.vr.cleanup()
    def zov(self, *a, vhod=None, kod=0):
        r = subprocess.run([PROBA, *a], input=vhod if vhod is not None else '', capture_output=True, text=True, env=self.env, timeout=30)
        self.vyvod += r.stdout + r.stderr; self.assertEqual(r.returncode, kod, (a, r.stdout, r.stderr)); return [json.loads(x) for x in r.stdout.splitlines()]
    def j(self, *a, **k): return self.zov(*a, **k)[-1]
    def klyuch(self, g=G1):
        self.j('vvod', vhod=KLYUCH)
        if g: self.j('vybrat', g)
    def skazhi(self, t, kod=0, kto='claude'): return self.j('skazhi', vhod=json.dumps({'kto': kto, 'tekst': t}), kod=kod)
    def teksty(self): return [t['text'] for p, t in self.s.bylo if t]

    def test_pusto_i_net_klyucha(self):
        s = self.j('status'); self.assertEqual((s['klyuch'], s['zvuchit'], s['predel'], s['gde']['zvonok']), (False, 'rodnoj', 30000, False)); self.assertFalse(os.path.exists(self.p))      # status ничего не создаёт
        for a in (['golosa'], ['vybrat', G1], ['proba', G1], ['balans']): self.assertEqual(self.j(*a, kod=1)['prichina'], 'net_klyucha')
        r = self.skazhi('Готово.', kod=1); self.assertEqual((r['prichina'], r['govorit'], r['ostatok']), ('rodnoj', 'rodnoj', 'Готово.')); self.assertEqual(self.s.bylo, [])
    def test_put(self):
        self.klyuch(None); d = self.j('golosa'); self.assertEqual([g['id'] for g in d['golosa']], [G1, G2]); self.assertEqual(d['skryto'], 3)
        self.assertEqual(self.j('vybrat', 'Klon2', kod=1)['prichina'], 'golosa_net')
        x = self.zov('proba', G2); self.assertEqual((x[0]['sobytie'], x[1]['ok']), ('zvuk', True)); self.assertEqual(self.j('status')['zvuchit'], 'rodnoj')      # проба не выбирает
        s = self.j('vybrat', G1); self.assertEqual((s['zvuchit'], s['golos']['imya']), ('vybrannyj', 'Первый'))
        self.assertEqual(self.j('skorost', '1,2')['skorost'], 1.2)
        for a in ('5', 'nan', 'x', '0.1'): self.j('skorost', a, kod=2)
        self.assertTrue(self.skazhi('Сайт выложен. Всё работает.')['ok']); s = self.j('status')
        n = sum(map(len, self.teksty())); self.assertEqual((s['rashod']['simvolov'], s['rashod']['otvetov'], s['rashod']['prob']), (n, 1, 1)); self.assertGreater(s['rashod']['kreditov'], 0)
        r = self.j('rodnoj'); self.assertEqual((r['zvuchit'], r['prichina'], r['prezhnij']['id']), ('rodnoj', '', G1))
        self.assertEqual(self.j('balans')['ostalos'], 900); self.assertEqual(self.j('klyuch-ubrat')['klyuch'], False)
    def test_neverny_klyuch(self):
        self.assertEqual(self.j('vvod', vhod='nepravilnyj' + 'x' * 20, kod=1)['prichina'], 'klyuch_nevernyj'); self.assertFalse(self.j('status')['klyuch'])
        self.klyuch(); open(os.path.join(self.p, 'klyuch'), 'w').write('otozvan' + 'x' * 20)      # отозвали уже после выбора
        r = self.skazhi('Готово.', kod=1); self.assertEqual((r['prichina'], r['ostatok']), ('klyuch_nevernyj', 'Готово.'))
        s = self.j('status'); self.assertEqual((s['zvuchit'], s['prichina'], s['rashod']['simvolov'], s['prezhnij']['id']), ('rodnoj', 'klyuch_nevernyj', 0, G1))
        self.assertEqual(self.j('vvod', vhod=KLYUCH)['prichina'], '')
    def test_net_prav(self):
        self.klyuch(); self.s.rezhim = 'prava'; self.assertEqual(self.skazhi('Да.', kod=1)['prichina'], 'klyuchu_net_prav')
    def test_konchilis_simvoly(self):
        self.klyuch(); self.s.rezhim = 'kvota'; self.assertEqual(self.skazhi('Готово.', kod=1)['prichina'], 'konchilis_simvoly')
        s = self.j('status'); self.assertEqual((s['zvuchit'], s['rashod']['simvolov']), ('rodnoj', 0)); n = len(self.s.bylo); self.skazhi('Ещё.', kod=1); self.assertEqual(len(self.s.bylo), n)      # больше не стучится
    def test_konchilis_na_seredine(self):
        self.klyuch(); self.s.rezhim = 'kvota2'; a, b = 'Первое предложение. ' * 20, 'Второе предложение. ' * 20
        r = self.skazhi(a + b, kod=1); t = self.teksty(); self.assertEqual(r['ostatok'], ' '.join([t[1], *([(a + b).strip()[len(t[0]) + len(t[1]) + 2:]] if len(t[0]) + len(t[1]) + 2 < len((a + b).strip()) else [])])); self.assertEqual(self.j('status')['rashod']['simvolov'], len(t[0]))
    def test_set_propala(self):
        self.klyuch(); a = self.env['KLODIK_PROBA_ADRES']; self.env['KLODIK_PROBA_ADRES'] = 'http://127.0.0.1:1'
        r = self.skazhi('Готово.', kod=1); self.assertEqual((r['prichina'], r['govorit'], r['ostatok']), ('net_seti', 'rodnoj', 'Готово.'))
        s = self.j('status'); self.assertEqual((s['zvuchit'], s['rashod']['simvolov']), ('vybrannyj', 0)); d = self.j('golosa'); self.assertTrue(d['iz_pamyati'] and len(d['golosa']) == 2)
        self.env['KLODIK_PROBA_ADRES'] = a; self.assertTrue(self.skazhi('Готово.')['ok'])      # связь вернулась — выбранный голос тоже
    def test_molchit_i_obryv(self):
        self.klyuch(); self.s.rezhim = 'obryv'; self.assertEqual(self.skazhi('Готово.', kod=1)['prichina'], 'net_seti'); self.assertEqual(self.j('status')['rashod']['simvolov'], 7)      # дошло ли — неизвестно, считаем потраченным
        self.s.rezhim = 'molchit'; t = time.time(); self.assertEqual(self.skazhi('Готово.', kod=1)['prichina'], 'net_seti'); self.assertLess(time.time() - t, 5.5)
    def test_sboi(self):
        self.klyuch()
        for r, p in (('500', 'sboj_servera'), ('429', 'zanyato')): self.s.rezhim = r; self.assertEqual(self.skazhi('Да.', kod=1)['prichina'], p); self.assertEqual(self.j('status')['zvuchit'], 'vybrannyj')
        self.s.rezhim = 'net_golosa'; self.assertEqual(self.skazhi('Да.', kod=1)['prichina'], 'golosa_net'); self.assertEqual(self.j('status')['zvuchit'], 'rodnoj')
    def test_predel(self):
        self.klyuch(); self.j('predel', '10'); self.assertTrue(self.skazhi('Готово.')['ok']); n = len(self.s.bylo)
        r = self.skazhi('Ещё один ответ.', kod=1); self.assertEqual((r['prichina'], r['ostatok']), ('predel', 'Ещё один ответ.')); self.assertEqual(len(self.s.bylo), n)      # наружу не ушло
        s = self.j('status'); self.assertEqual((s['zvuchit'], s['prichina'], s['rashod']['simvolov'], s['ostalos']), ('rodnoj', 'predel', 7, 3))
        self.env['KLODIK_PROBA_MESYAC'] = '2099-01'; s = self.j('status'); self.assertEqual((s['ostalos'], s['prichina'], s['zvuchit']), (10, '', 'rodnoj')); del self.env['KLODIK_PROBA_MESYAC']
        self.j('predel', '7'); self.assertEqual(self.j('vybrat', G1, kod=1)['prichina'], 'predel'); self.j('predel', '14'); self.j('vybrat', G1); self.assertTrue(self.skazhi('Готово.')['ok']); self.assertEqual(self.j('status')['prichina'], 'predel')      # ровно под предел
        for a in ('-1', 'x', '99999999999999999999'): self.j('predel', a, kod=2)
    def test_schet_vmeste(self):
        self.klyuch(); p = [subprocess.Popen([PROBA, 'predel', str(1000 + i)], env=self.env, stdout=subprocess.DEVNULL) for i in range(12)]; self.skazhi('Готово.'); [x.wait() for x in p]
        self.assertEqual(self.j('status')['rashod']['simvolov'], 7)
        open(os.path.join(self.p, 'sost.json'), 'w').write('{'); self.assertEqual(self.skazhi('Да.', kod=1)['prichina'], 'zapis'); self.assertEqual(self.j('rodnoj', kod=1)['prichina'], 'zapis')      # битый счёт не обнуляется
    def test_stop(self):
        self.klyuch(); self.s.rezhim = 'dolgo'
        for kak in ('stop', 'rodnoj', 'signal'):
            if kak != 'stop': self.j('vybrat', G1)
            p = subprocess.Popen([PROBA, 'skazhi'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=self.env); p.stdin.write(json.dumps({'kto': 'claude', 'tekst': 'Долгий ответ.'})); p.stdin.close()
            self.assertEqual(json.loads(p.stdout.readline())['sobytie'], 'zvuk'); self.assertTrue(self.j('status')['govorit']); self.assertEqual(self.j('proba', G1, kod=1)['prichina'], 'uzhe_govorit')
            t = time.time(); p.send_signal(signal.SIGTERM) if kak == 'signal' else self.j(kak); r = json.loads(p.stdout.readline()); p.wait(3); p.stdout.close()
            self.assertEqual(r['prichina'], 'ostanovleno'); self.assertNotIn('govorit', r); self.assertLess(time.time() - t, 1); self.assertFalse(self.j('status')['govorit'])
        self.assertFalse(self.j('stop')['govoril'])
    def test_tolko_slova_claude(self):
        self.klyuch(); n = len(self.s.bylo)
        for v in ('', 'просто текст', '[]', json.dumps({'tekst': 'Готово.'}), json.dumps({'kto': 'chelovek', 'tekst': 'Готово.'})): self.assertEqual(self.j('skazhi', vhod=v, kod=2)['prichina'], 'vvod')
        self.assertEqual(self.skazhi('```\nls\n```', kod=1)['prichina'], 'pusto'); self.assertEqual(self.skazhi('слово ' * 600, kod=1)['prichina'], 'dlinno'); self.assertEqual(len(self.s.bylo), n)
    def test_chistka(self):
        def c(t): return self.j('chistka', vhod=t)
        for t, net in (('Позвони +7 700 000-00-00 сегодня', '700'), ('Пиши на ivan.petrov@example.com сегодня', 'petrov'), ('Пароль: Zima2026! не теряй', 'Zima'), ('код 4821 введи', '4821'), ('Файл /Users/anna/x.py готов', 'anna'), ('Ключ sk_abcdef1234567890abcd лежит', 'abcdef'),
                       ('Смотри https://example.com/a?token=77 там', 'token'), ('```\nsecret=1\n``` Готово', 'secret'), ('ИИН 000000000000 записан', '000000'), ('Открой ~/x/y.md', 'y.md'), ('Правка в `tools/a/b.py`', 'tools')): self.assertNotIn(net, c(t)['t'], t)
        for t in ('Сегодня 01.02.2025 23:21, писем 184 на 1 440 000 знаков.', 'Готово: 5 из 7, да или нет?', 'Поезд 1523 уехал в 18:40.'): self.assertEqual(c(t)['t'], t)
        self.assertEqual(c('## Итог\n- **Сайт** [выложен](https://a.b/c)\n- Тесты прошли')['t'], 'Итог Сайт выложен Тесты прошли')
        k = c('Длинное предложение про сайт и погоду. ' * 60 + 'а' * 1300)['kuski']; self.assertTrue(all(len(x) <= 500 for x in k)); self.assertEqual(''.join(k).replace(' ', ''), ('Длинное предложение про сайт и погоду. ' * 60 + 'а' * 1300).replace(' ', ''))
    def test_chuzhoj_adres_i_pustoj_spisok(self):
        chuzhoj = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Server); chuzhoj.rezhim, chuzhoj.bylo = '', []; threading.Thread(target=chuzhoj.serve_forever, daemon=True).start()
        self.klyuch(); self.s.rezhim, self.s.kuda = 'chuzhoj', f'http://127.0.0.1:{chuzhoj.server_port}/v1/voices'; self.skazhi('Да.', kod=1); self.j('golosa', kod=1); self.assertEqual(chuzhoj.bylo, []); chuzhoj.shutdown(); chuzhoj.server_close()
        self.s.rezhim = 'pusto'; d = self.j('golosa'); self.assertEqual(d['golosa'], []); self.assertTrue(d['slova'])
    def test_samoproverka(self):
        o = self.j('samoproverka', 'okno') if not os.makedirs(self.p, mode=0o700, exist_ok=True) else None; self.assertEqual((o['zashchishcheno'], o['esc'], o['enter'], o['vstavka'], o['vidno']), (True, True, True, True, False)); os.chmod(os.path.join(self.p, 'okno.png'), 0o600)
        if k := os.environ.get('OKNO_PNG'): open(k, 'wb').write(open(os.path.join(self.p, 'okno.png'), 'rb').read())
        z = self.j('samoproverka', 'zvuk'); self.assertTrue(.9 < z['1.0'] < 2 and .7 < z['1.25'] < 1.8, z)
    def test_svyazka(self):
        self.env['HOME'] = os.path.expanduser('~'); s = self.j('samoproverka', 'svyazka'); self.assertEqual(s, {'do': False, 'est': True, 'raz': True, 'dva': True, 'posle': False})
    def test_gotovaya_sborka(self):
        b = open(GOTOV, 'rb').read(); self.assertNotIn(b'KLODIK_PROBA', b); self.assertNotIn(b'127.0.0.1', b)      # адрес и место ключа снаружи не подменить


if __name__ == '__main__':
    for a in (['proba'], []): subprocess.run([os.path.join(TUT, 'sobrat.sh'), *a], check=True, stdout=subprocess.DEVNULL)
    unittest.main(verbosity=1, warnings='ignore')
