#!/usr/bin/env python3
"""Рост и настройки Клодика переживают перезапуск: прежний файл, новый, пустой, битый; смена яркости не обрывает перетаскивание. Окон на экране нет, настоящий Клодик и Duet не участвуют."""
import json, os, socket, subprocess, sys, tempfile, time, unittest
from glob import glob

TUT = os.path.dirname(os.path.abspath(__file__))
KOROB = tempfile.TemporaryDirectory(prefix='kl', dir='/tmp'); BIN = KOROB.name + '/klodik'   # путь связи — не длиннее 104 знаков


def setUpModule(): subprocess.run(['swiftc', '-swift-version', '5', '-wmo', '-suppress-warnings', '-o', BIN, *glob(TUT + '/*.swift'), *glob(TUT + '/mikser/*.swift')], check=True)
def tearDownModule(): KOROB.cleanup()


class Nastrojki(unittest.TestCase):
    def setUp(self): self.d = tempfile.mkdtemp(dir=KOROB.name); self.f = self.d + '/nastrojki.json'; self.p = None
    def tearDown(self): self.stoj()

    def stoj(self):
        if self.p: self.p.kill(); self.p.wait(); self.p = None

    def skazhi(self, x):
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(5); s.connect(self.d + '/svjaz.sock'); s.sendall((x + '\n').encode()); b = b''
            while not b.endswith(b'\n'): b += s.recv(65536)
        return b.decode().strip()

    def pusk(self, fajl=None):
        """Перезапуск; fajl — что лежит в настройках, None — как осталось."""
        self.stoj()
        if fajl is not None:
            with open(self.f, 'w') as f: f.write(fajl)
        self.p = subprocess.Popen([BIN, self.d], env={**os.environ, 'KLODIK_PROBA': '1', 'KLODIK_NEVIDIMO': '1', 'KLODIK_DUET': 'net.takogo.duet'}, stderr=subprocess.DEVNULL)
        for _ in range(100):
            time.sleep(0.05)
            try: return json.loads(self.skazhi('?'))
            except (OSError, ValueError): self.assertIsNone(self.p.poll(), 'программа упала')
        self.fail('программа не ответила')

    def fajl(self):
        with open(self.f) as f: return json.load(f)

    def test_prezhnij(self):
        s = self.pusk('{"rost":92.493344907407447,"spokojno":false,"vidno":1}')      # настройки прежней версии
        self.assertAlmostEqual(s['rost'], 92.4933449, 5); self.assertAlmostEqual(s['telo'][3], 92.5, 1)
        self.skazhi('pravaya'); self.assertTrue(json.loads(self.skazhi('?'))['pult'])   # первое открытие пульта переписывает файл
        n = self.fajl(); self.assertEqual(n['vid'], 2); self.assertAlmostEqual(n['rost'], 92.4933449, 5); self.assertAlmostEqual(self.pusk()['rost'], 92.4933449, 5)

    def test_novyj_vybor(self):
        for nach in ('{"rost":92.5,"spokojno":true,"vidno":0.5}', '{"rost":44,"vid":2,"vidno":0.5,"spokojno":true}'):
            self.pusk(nach); self.skazhi('pravaya'); self.skazhi('razmer 0.75'); self.assertAlmostEqual(self.fajl()['rost'], 90.5, 1)
            s = self.pusk(); self.assertAlmostEqual(s['rost'], 90.5, 1); self.assertEqual((s['neprozr'], s['tiho']), (0.5, True))

    def test_kraya(self):
        for bylo, stalo in ((180, 110), (10, 32), (44, 44)): self.assertEqual(self.pusk(json.dumps({'rost': bylo}))['rost'], stalo)

    def test_pustoj_i_bityj(self):
        for x in ('', '{"rost":92.4', '[]', 'null', '{"rost":"большой"}', '{"rost":null}', '{}', '\x00\x00'):
            s = self.pusk(x); self.assertEqual((s['rost'], s['neprozr']), (44, 1), repr(x))
        self.skazhi('pravaya'); self.skazhi('razmer 0.75'); self.assertAlmostEqual(self.pusk()['rost'], 90.5, 1)   # после битого файла выбор снова сохраняется

    def test_yarkost_ne_obryvaet(self):
        self.pusk(); self.assertEqual(self.skazhi('zazhal'), 'true')
        self.assertEqual(self.skazhi('yarkost'), 'true')       # мониторы те же, сменилась яркость — тащим дальше
        self.assertEqual(self.skazhi('monitor'), 'false')      # монитор другой — встал на место

    def test_fajla_net(self): self.assertEqual(self.pusk()['rost'], 44)


if __name__ == '__main__': unittest.main(argv=[sys.argv[0], *sys.argv[1:]])
