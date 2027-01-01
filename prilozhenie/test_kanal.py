#!/usr/bin/env python3
"""Канал с чатом на подставном звонке: щелчок звонит, слова идут, кнопки зовут команду, обрыв и ошибки словами, звонок через мост виден. Окон на экране нет; настоящие Claude и Duet не участвуют."""
import http.server, json, os, shutil, socket, subprocess, sys, tempfile, threading, time, unittest
from glob import glob

TUT = os.path.dirname(os.path.abspath(__file__)); KOROB = tempfile.TemporaryDirectory(prefix='kk', dir='/tmp'); BIN = os.environ.get('KLODIK_BIN') or KOROB.name + '/klodik'


def setUpModule():
    if 'KLODIK_BIN' not in os.environ: subprocess.run(['nice', '-n', '15', 'swiftc', '-swift-version', '5', '-wmo', '-suppress-warnings', '-o', BIN, *glob(TUT + '/*.swift'), *glob(TUT + '/mikser/*.swift')], check=True)
    if not os.path.isdir(sh := os.path.dirname(BIN) + '/shrift'): shutil.copytree(TUT + '/shrift', sh)   # как в программе: Resources/shrift
def tearDownModule(): KOROB.cleanup()


class Sluzhba(http.server.BaseHTTPRequestHandler):
    """Как настоящий: без «golos» (стоит сейчас) или с ним (новая сборка)."""
    def log_message(self, *a): pass
    def do_GET(self):
        r = subprocess.run([TUT + '/proba_zvonok.py', 'sostoyanie'], capture_output=True, env={**os.environ, 'PROBA_PAPKA': self.server.papka}); o = json.loads(r.stdout)
        d = {k: o.get(k) for k in ('zvonok', 'mikrofon', 'chat')} | {'zanyato': False} | {k: o[k] for k in ('most',) if k in o}
        b = json.dumps(d).encode(); self.send_response(200 if o['ok'] else 502); self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)


class Osnova(unittest.TestCase):
    """Невидимый Клодик с подставным звонком: общее для всех проб канала."""
    def setUp(self): self.d = tempfile.mkdtemp(dir=KOROB.name); self.p = self.srv = None
    def tearDown(self):
        if self.p: self.p.kill(); self.p.wait()
        if self.srv: self.srv.shutdown(); self.srv.server_close()

    def skazhi(self, *x):
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(5); s.connect(self.d + '/svjaz.sock'); s.sendall(('\n'.join(x) + '\n').encode()); b = b''
            while not b.endswith(b'\n'): b += s.recv(65536)
        return b.decode().strip()
    def navedi(self): t = self.st()['telo']; self.skazhi(f'kursor {t[0] + t[2] / 2} {t[1] + t[3] / 2}', '?')      # мышь на Клодике: кнопки видны
    def uberi(self): self.skazhi('kursor -9999 -9999', '?')
    def st(self): return json.loads(self.skazhi('?'))
    def k(self): return self.st()['kanal']
    def zhdi(self, f, sek=8, chto=''):
        d = time.time() + sek
        while time.time() < d:
            if f(): return
            time.sleep(0.05)
        self.fail(f'не дождались {chto}: {self.st()}')
    def zv(self, **x):
        o = {}
        try:
            with open(self.d + '/zv.json') as f: o = json.load(f)
        except (OSError, ValueError): pass
        with open(self.d + '/zv.json.t', 'w') as f: json.dump({**o, **x}, f)
        os.replace(self.d + '/zv.json.t', self.d + '/zv.json')
    def slova(self, *l):
        with open(self.d + '/slova.json.t', 'w') as f: json.dump(l, f)
        os.replace(self.d + '/slova.json.t', self.d + '/slova.json')
    def prosili(self, k=''):
        try:
            with open(self.d + '/zhurnal.txt') as f: return [x for x in f.read().splitlines() if x.startswith(k)]
        except OSError: return []

    def pusk(self, sluzhba=False, komanda=True, **env):
        e = {**os.environ, 'KLODIK_PROBA': '1', 'KLODIK_NEVIDIMO': '1', 'KLODIK_DUET': 'net.takogo.duet', 'PROBA_PAPKA': self.d, **env}
        if komanda: e['KLODIK_KOMANDA'] = TUT + '/proba_zvonok.py'
        if sluzhba: self.srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Sluzhba); self.srv.papka = self.d; threading.Thread(target=self.srv.serve_forever, daemon=True).start(); e['KLODIK_SLUZHBA'] = f'http://127.0.0.1:{self.srv.server_port}/zvonok'
        self.p = subprocess.Popen([BIN, self.d], env=e, stderr=subprocess.DEVNULL); self.addCleanup(self.p.kill)
        for _ in range(100):
            time.sleep(0.05)
            try: self.st(); break
            except (OSError, ValueError): self.assertIsNone(self.p.poll(), 'программа упала')
        if komanda: self.zhdi(lambda: self.k()['znaem'], chto='первого ответа')
        self.skazhi('podlog razgovor=0 znaem=1')   # этот Мак может быть на настоящем звонке — его не видеть


class Kanal(Osnova):
    def test_shchelchok_zvonit(self):
        self.pusk(); self.skazhi('chat {"id": "session_nash123456", "imya": "Наш"}', '?'); self.skazhi('klik'); self.assertEqual(self.k()['delo'], 'Звоню…'); self.zhdi(lambda: self.k()['idet'])
        self.assertEqual(self.prosili('nachat'), ['nachat session_nash123456']); self.assertFalse(self.st()['pult'])
        self.slova(['ya', 'Привет, Клодик'], ['klod', 'Привет, друг']); self.zhdi(lambda: self.k()['replik'] == 2, chto='слов'); self.assertEqual(self.skazhi('replika 1'), 'klod Привет, друг')
        self.slova(['ya', 'Привет, Клодик'], ['klod', 'Привет, друг'], ['klod', 'Вижу звонок и пишу слова прямо здесь.']); self.zhdi(lambda: self.k()['replik'] == 3); self.assertEqual(self.st()['nastroj'], 'govorit')
        self.assertEqual(self.skazhi('knopka_k mik'), 'не видно'); self.navedi()      # без мыши кнопок нет
        self.zhdi(lambda: self.skazhi('knopka_k mik') == 'ок' and self.k()['delo'] == 'Выключаю микрофон…', chto='что кнопки ожили: полторы секунды после соединения щелчок не в счёт'); self.zhdi(lambda: self.k()['mik'] is False and not self.k()['delo']); self.assertEqual(self.prosili('mikrofon'), ['mikrofon vykl']); self.skazhi('knopka_k mik'); self.zhdi(lambda: self.k()['mik'] is True and not self.k()['delo'])
        for kn, zhdu, pole in (('mik', 'mikrofon vykl', 'mik'), ('golos', 'golos vykl', 'golos')):
            self.assertEqual(self.skazhi('knopka_k ' + kn), 'ок'); self.zhdi(lambda: self.k()[pole] is False and not self.k()['delo']); self.assertIn(zhdu, self.prosili())
        self.skazhi('knopka_k mik'); self.zhdi(lambda: self.k()['mik'] is True and not self.k()['delo']); self.assertIn('mikrofon vkl', self.prosili())
        self.skazhi('klik'); self.zhdi(lambda: self.k()['mik'] is False and not self.k()['delo']); self.assertEqual(self.prosili('prervat'), [])      # щелчок по Клодику на звонке — микрофон, а не трубка
        self.skazhi('oblako'); self.assertEqual(self.skazhi('knopka_k krest'), 'ок'); self.skazhi('oblako'); self.skazhi('esc'); self.assertEqual(self.skazhi('knopka_k krest'), 'не видно'); self.assertTrue(self.k()['idet'])      # Esc закрывает чат, звонок идёт
        self.skazhi('knopka_k trubka'); self.zhdi(lambda: not self.k()['idet'] and not self.k()['delo']); self.assertEqual(len(self.prosili('prervat')), 1)
        self.assertEqual(self.k()['replik'], 3)      # слова можно дочитать и после звонка

    def test_na_disk_ni_slova(self):
        self.zv(zvonok=True, mikrofon=True, chat='session_tajna12345', nachalo=time.time() - 60); self.slova(['ya', 'сокровенное слово']); self.pusk(); self.zhdi(lambda: self.k()['replik'] == 1)
        self.skazhi('otvet {"id": "o1", "tekst": "сокровенное слово"}', '?')
        self.assertNotIn('сокровенное', self.skazhi('?'))
        for f in glob(self.d + '/**', recursive=True):
            if os.path.isfile(f) and os.path.basename(f) != 'slova.json':
                with open(f, 'rb') as h: b = h.read(); self.assertNotIn('сокровенное'.encode(), b, f); self.assertNotIn(b'\\u0441\\u043e\\u043a\\u0440', b, f)

    def test_most_viden(self):
        """Звонок идёт через другой Мак, на этом Маке Claude не слушает: Клодик его видит — и в пульте тоже."""
        self.zv(zvonok=True, mikrofon=True, golos=True, chat='session_most123456', nachalo=time.time() - 65, most={'mak': 'Другой Мак', 'svyaz': True, 'propala_s': 0, 'zaderzhka_ms': 200}); self.pusk(sluzhba=True)
        self.zhdi(lambda: self.k()['idet']); k = self.k(); self.assertEqual((k['mak'], k['mik'], k['golos']), ('Другой Мак', True, True))   # про голос служба молчит — спросили команду
        self.skazhi('pravaya'); v = self.skazhi('vidno'); self.assertIn('Настройки', v); self.assertNotIn('серая', v); self.skazhi('esc')      # в настройках серых кнопок нет, звонком правят кнопки у Клодика
        time.sleep(1.5); self.navedi(); self.assertEqual(self.skazhi('knopka_k golos'), 'ок'); self.zhdi(lambda: self.k()['golos'] is False); self.assertEqual(self.prosili('golos'), ['golos vykl'])
        self.skazhi('esc'); self.zv(most={'mak': 'Другой Мак', 'svyaz': False, 'propala_s': 7}); self.zhdi(lambda: self.k()['svyaz'] is False)

    def test_otmena(self):
        self.zv(medlenno=1.2); self.pusk(); self.skazhi('klik'); self.assertEqual(self.k()['delo'], 'Звоню…'); self.skazhi('klik'); self.assertEqual(self.k()['delo'], 'Отменяю…')
        self.zhdi(lambda: self.prosili('prervat') and not self.k()['idet'] and not self.k()['delo'], chto='отмены'); self.assertEqual(len(self.prosili('nachat')), 1)

    def test_beda(self):
        self.pusk(); self.zv(beda='Другой Мак не на связи: выключен, спит или без интернета.'); self.skazhi('klik'); self.zhdi(lambda: self.k()['beda']); self.assertEqual(self.k()['beda'], 'Другой Мак не на связи: выключен, спит или без интернета.'); self.assertFalse(self.k()['idet'])

    def test_slov_net(self):
        self.zv(zvonok=True, mikrofon=True, chat='session_bezslov1234', net_slov=True); self.pusk(); self.zhdi(lambda: self.k()['slova'].startswith('beda')); self.assertIn('нет выключателя голоса', self.k()['slova'])
        self.zv(net_slov=False); self.slova(['klod', 'Появилось']); self.zhdi(lambda: self.k()['replik'] == 1, 9)

    def test_chat_chetyre(self):
        """Открытый чат — последние четыре реплики целиком, без прокрутки; длинные — сколько вошло."""
        self.zv(zvonok=True, mikrofon=True, chat='session_dlinnyj123'); self.slova(*[['klod' if i % 2 else 'ya', f'Реплика номер {i}'] for i in range(40)]); self.pusk(); self.zhdi(lambda: self.k()['replik'] == 40); self.skazhi('oblako'); v = self.skazhi('nadpisi')
        self.assertEqual([i for i in range(10, 40) if f'номер {i}' in v], [36, 37, 38, 39]); self.slova(*[['klod', f'{i} ' + 'длинная речь ' * 30] for i in range(41)]); self.zhdi(lambda: self.k()['replik'] == 41); self.assertLessEqual(json.loads(self.skazhi('ramki'))['4'][3], 560)

    def test_odna_replika(self):
        """На звонке видна одна последняя фраза Claude, до двух строк, 6 секунд; ни часов, ни его слов, ни кнопок. Микрофон выключен — видно всегда, значок один."""
        self.zv(zvonok=True, mikrofon=True, golos=True, chat='session_nash123456', nachalo=time.time()); self.slova(['ya', 'Мои слова']); self.pusk(); self.zhdi(lambda: self.k()['replik'] == 1); self.assertNotIn('4', json.loads(self.skazhi('ramki')))
        self.slova(['ya', 'Мои слова'], ['klod', 'Первая фраза вошла. ' + 'Вторая очень длинная и не войдёт ' * 9]); self.zhdi(lambda: self.k()['replik'] == 2); self.assertEqual(self.skazhi('nadpisi'), 'Первая фраза вошла.'); self.zhdi(lambda: '4' not in json.loads(self.skazhi('ramki')), 7, 'что слова погасли')
        self.navedi(); v = self.skazhi('nadpisi'); self.assertIn('Первая фраза', v); self.assertIn('[Положить]', v); self.uberi(); self.assertNotIn('4', json.loads(self.skazhi('ramki')))
        self.zv(mikrofon=False); self.zhdi(lambda: self.k()['mik'] is False); self.assertEqual(self.skazhi('nadpisi'), '[Микрофон выключен]'); time.sleep(6.5); self.assertEqual(self.skazhi('nadpisi'), '[Микрофон выключен]'); self.assertFalse(self.st()['znachok'])

    def test_mikrofon_neizvesten(self):
        """Claude не сказал ни про микрофон, ни в каком чате звонок: о микрофоне молчим, слова берём из главного чата."""
        self.zv(zvonok=True, mikrofon=None, golos=True, chat=''); self.slova(['klod', 'Слышу тебя']); self.pusk(); self.zhdi(lambda: self.k()['idet']); self.assertEqual(self.k()['replik'], 0)
        self.skazhi('chat {"id": "session_nash123456", "imya": "Наш"}', '?'); self.zhdi(lambda: self.k()['replik'] == 1, chto='слов главного чата'); self.assertEqual(self.skazhi('nadpisi'), 'Слышу тебя'); self.navedi(); v = self.skazhi('nadpisi'); self.assertNotIn('икрофон', v); self.assertIn('[Положить]', v); self.uberi()
        self.zv(chat='session_nash123456', mikrofon=True); time.sleep(2.6); self.assertEqual(self.k()['replik'], 1); self.assertEqual(len(self.prosili('razgovor session_nash123456 ')) and len({x.split()[1] for x in self.prosili('razgovor')}), 1); self.zv(mikrofon=False); self.zhdi(lambda: 'Микрофон выключен' in self.skazhi('nadpisi'))

    def test_neyasnyj_molchit(self):
        """Разговор в Duet без разрешения «Обход защиты системы и приложений»: о микрофоне ни слова и ни значка сам Клодик не выводит; подсказка — под мышью и сама гаснет. Точно выключен — видно."""
        okna = lambda: set(json.loads(self.skazhi('ramki'))); self.pusk(); self.skazhi('podlog razgovor=1 znaem=1 neyasno=1'); time.sleep(0.5); self.assertEqual(self.st()['mik'], 'neyasno'); self.assertFalse(self.st()['znachok']); self.assertEqual(okna(), {'0'})
        self.skazhi('navel 1'); self.zhdi(lambda: '2' in okna(), 2, 'подсказки под мышью'); self.zhdi(lambda: '2' not in okna(), 6, 'что подсказка погасла')
        self.skazhi('pravaya'); v = self.skazhi('vidno'); self.assertIn('[Микрофон|]', v); self.assertNotIn('не видно', v); self.assertNotIn('не вижу', v); self.skazhi('esc')
        self.skazhi('podlog neyasno=0 mik=0'); self.assertTrue(self.st()['znachok']); self.skazhi('pravaya'); self.assertIn('[Микрофон выключен|', self.skazhi('vidno'))

    def test_shrift(self):
        """Везде наш скруглённый шрифт из самой программы — облачко, пульт, подсказки, подписи кнопок. Подпись ушла вместе с мышью или кнопкой."""
        self.zv(zvonok=True, mikrofon=True, chat='session_nash123456'); self.slova(['klod', 'Қайырлы таң, ₸']); self.pusk(); self.zhdi(lambda: self.k()['replik'] == 1); self.navedi()
        self.skazhi('podmysh mik'); self.zhdi(lambda: self.skazhi('podpis') == 'Выключить микрофон', chto='подписи под мышью'); self.skazhi('podmysh'); self.assertEqual(self.skazhi('podpis'), '')
        self.skazhi('podmysh mik'); self.zhdi(lambda: self.skazhi('podpis')); self.uberi(); self.zhdi(lambda: not self.skazhi('podpis'), 2, 'ухода подписи вместе с кнопкой')
        self.navedi(); self.skazhi('oblako'); self.skazhi('pravaya'); self.skazhi('knopka vid'); est, *imena = self.skazhi('shrift').split(); self.assertEqual(est, 'true'); self.assertGreater(len(imena), 1); self.assertEqual([x for x in imena if not x.startswith('KlodikNunito-')], [])

    def test_ne_prosit(self):
        """Доступа нет — ни облачка, ни кнопки, ни вызова, который будит окно macOS."""
        n = lambda: self.skazhi('nadpisi') if '4' in json.loads(self.skazhi('ramki')) else ''
        with open(self.d + '/nastrojki.json', 'w') as f: json.dump({'prosil': True}, f)
        self.pusk(KLODIK_BEZ_DOSTUPA='1'); self.assertFalse(self.st()['dostup']); time.sleep(4); self.assertEqual(n(), ''); self.navedi(); self.assertNotIn('азреш', n()); self.uberi()
        self.skazhi('pravaya'); self.skazhi('podlog dostup=0 razgovor=1'); v = self.skazhi('vidno'); self.assertTrue(any(x in v for x in ('Говорить', 'Настройки', 'Разговор идёт')), v)
        for x in ('азреш', 'доступ', 'Обход'): self.assertNotIn(x, v)
        for f in glob(TUT + '/*.swift') + glob(TUT + '/mikser/*.swift') + glob(TUT + '/../golos/*.swift'):
            with open(f) as h: kod = h.read()
            for x in ('AXIsProcessTrustedWithOptions', 'kAXTrustedCheckOptionPrompt', 'x-apple.systempreferences', 'CGRequest', 'IOHIDRequestAccess', 'tapCreate'): self.assertNotIn(x, kod, f)

    def test_slova_vazhnee(self):
        """Реплика Claude важнее ошибки и карточки файла: они ждут, пока она видна, и возвращаются."""
        l = [['klod', 'Первая.']]; self.zv(zvonok=True, mikrofon=None, golos=True, chat='', nachalo=time.time()); self.slova(*l); self.pusk(); self.skazhi('chat {"id": "session_nash123456", "imya": "Наш"}', '?'); self.zhdi(lambda: self.k()['replik'] == 1)
        def novaya(t): l.append(['klod', t]); self.slova(*l); self.zhdi(lambda: self.k()['replik'] == len(l), chto=t)
        time.sleep(1.6); self.zv(beda='Не нажалось.'); self.skazhi('klik'); self.zhdi(lambda: self.k()['beda']); novaya('Вторая.'); self.assertEqual(self.skazhi('nadpisi'), 'Вторая.'); self.zhdi(lambda: self.skazhi('nadpisi') == 'Не нажалось.', 7, 'ошибки после слов')
        self.zv(beda=''); self.skazhi('bros ' + self.d + '/zv.json'); self.zhdi(lambda: self.k()['fajl'].startswith('ne')); self.zhdi(lambda: 'Не встал' in self.skazhi('nadpisi'), 8); novaya('Третья.'); self.assertEqual(self.skazhi('nadpisi'), 'Третья.')
        self.navedi(); self.assertIn('[Вставить]', self.skazhi('nadpisi')); self.uberi(); self.zhdi(lambda: '[Вставить]' in self.skazhi('nadpisi'), 7, 'карточки после слов')

    def test_vplotnuyu(self):
        """Облачко вплотную к Клодику, где бы он ни стоял; у правого края — слева от него."""
        self.zv(zvonok=True, mikrofon=False, chat='session_nash123456'); self.pusk(); self.zhdi(lambda: self.k()['idet']); storony = set()
        for dx in (-9000, 500, 9000):
            self.skazhi(f'tashi {dx} 0'); self.zhdi(lambda: self.st()['scenka'] != 'idet', 5); time.sleep(0.2); o, t = json.loads(self.skazhi('ramki'))['4'], self.st()['telo']; sprava = o[0] > t[0]; storony.add(sprava)
            self.assertLessEqual(abs(o[0] - t[0] - t[2] if sprava else t[0] - o[0] - o[2]), 14, (o, t)); self.assertTrue(-1 <= t[1] - o[1] <= o[3], (o, t))   # у самого верха экрана облачко ниже Клодика
        self.assertEqual(storony, {True, False})

    def test_novyj_zvonok_novye_slova(self):
        self.zv(zvonok=True, mikrofon=True, chat='session_pervyj1234'); self.slova(['ya', 'Первый']); self.pusk(); self.zhdi(lambda: self.k()['replik'] == 1); self.zv(zvonok=False); self.zhdi(lambda: not self.k()['idet'])
        self.slova(['ya', 'Второй']); self.zv(zvonok=True, chat='session_vtoroj1234'); self.zhdi(lambda: self.k()['idet'] and self.k()['replik'] == 1); self.assertEqual(self.skazhi('replika 0'), 'ya Второй')

    def test_otvet_bez_zvonka(self):
        vidno = lambda: self.skazhi('otvet_vidno') != '0'; novyj = lambda i: self.skazhi('otvet ' + json.dumps({'id': i, 'tekst': 'Готово, сайт обновлён. ' * 18}, ensure_ascii=False), '?')
        self.pusk(); self.skazhi('otvet {"id": "a", "tekst": "Старый ответ"}', '?'); self.assertFalse(vidno()); self.navedi(); self.assertIn('Старый ответ', self.skazhi('nadpisi')); self.assertIn('[Позвонить]', self.skazhi('nadpisi')); self.uberi(); self.assertFalse(vidno())
        novyj('b'); self.assertTrue(vidno()); self.assertEqual(self.st()['nastroj'], 'gotovo'); self.zhdi(lambda: not vidno(), 7, 'что ответ погас')
        self.skazhi('oblako'); self.assertEqual(self.skazhi('otvet_vidno'), '533'); self.skazhi('esc'); self.assertFalse(vidno())
        self.skazhi('pravaya'); self.skazhi('knopka vid'); self.skazhi('knopka slova'); novyj('v'); self.assertFalse(vidno()); self.skazhi('esc'); self.assertFalse(vidno())      # выключил слова — в покое тихо
        self.skazhi('pravaya'); self.skazhi('knopka vid'); self.skazhi('knopka slova'); self.skazhi('esc'); novyj('g'); self.assertTrue(vidno())
        self.skazhi('nad 1'); self.assertEqual(self.st()['nastroj'], 'pojmal'); self.skazhi('nad 0')

    def test_bez_komandy_po_staromu(self):
        self.pusk(komanda=False); self.assertFalse(self.k()['est']); self.skazhi('klik'); self.assertTrue(self.st()['pult'])

    def test_bez_zvonka(self):
        """Команды звонка нет — так Клодик стоит у большинства: щелчок открывает настройки, трубки нигде нет, ответ виден, файл — в буфер обмена."""
        self.pusk(komanda=False, KLODIK_KANAL='1', KLODIK_BEZ_DOSTUPA='1', KLODIK_BUFER=f'klodik.proba.bez.{os.getpid()}'); k = self.k(); self.assertTrue(k['est']); self.assertFalse(k['zvonki'])
        self.navedi(); t = self.skazhi('nadpisi'); self.assertIn('Брось сюда файл', t); self.assertNotIn('звон', t.lower()); self.uberi()
        self.skazhi('otvet {"id": "a", "tekst": "Старый"}', 'otvet {"id": "b", "tekst": "Готово, тесты прошли."}', '?'); self.assertIn('тесты прошли', self.skazhi('nadpisi'))
        self.skazhi('klik'); self.assertTrue(self.st()['pult']); v = self.skazhi('vidno'); self.assertIn('Настройки', v); self.assertNotIn('Позвонить', v); self.skazhi('esc'); self.assertFalse(self.st()['pult'])
        f = self.d + '/Мой файл.txt'; open(f, 'w').close(); self.skazhi('bros ' + f); self.zhdi(lambda: self.k()['fajl'] == 'skopirovan'); self.assertIn('⌘V', self.skazhi('nadpisi')); self.assertEqual(self.skazhi('knopka_k ubrat'), 'ок'); self.assertEqual(self.k()['fajl'], '')

    def test_fajl_nekuda(self):
        """Чата на экране нет: слова ясные, файл ждёт, убирается кнопкой."""
        f = self.d + '/Мой файл.txt'; open(f, 'w').close(); self.pusk(); self.skazhi('chat {"id": "session_nash123456", "imya": "Наш"}', '?'); self.assertEqual(self.skazhi('bros ' + f), 'true'); self.zhdi(lambda: self.k()['fajl'].startswith('ne')); self.assertEqual(self.k()['zhdut'], 1)
        self.assertIn('Чат не открыт', self.k()['fajl']); self.skazhi('bros ' + self.d + '/zhurnal.txt'); self.zhdi(lambda: self.k()['fajl'].startswith('ne')); self.assertEqual(self.k()['zhdut'], 2)
        self.assertEqual(self.skazhi('knopka_k ubrat'), 'ок'); self.assertEqual((self.k()['fajl'], self.k()['zhdut']), ('', 0)); self.assertTrue(os.path.exists(f))


if __name__ == '__main__': unittest.main(argv=[sys.argv[0], *sys.argv[1:]])
