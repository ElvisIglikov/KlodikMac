#!/usr/bin/env python3
"""Файл — только в свой чат, один раз, прежний буфер обмена цел. Чат подставной (proba/chat.swift), буфер отдельный, окна невидимы; настоящий Claude и настоящий буфер обмена не участвуют. Пробам Vlozhenie нужен «Обход защиты системы и приложений» у того, кто запускает; BezDostupa — нет."""
import json, os, subprocess, sys, time, unittest
import test_kanal as K
from test_kanal import TUT, Osnova, tearDownModule
NASH, CHUZHOJ = 'session_nash123456', 'session_chuzhoj9999'; CHAT = K.KOROB.name + '/chat'; BUFER = f'klodik.proba.bufer.{os.getpid()}'


def setUpModule(): K.setUpModule(); subprocess.run(['nice', '-n', '15', 'swiftc', '-swift-version', '5', '-suppress-warnings', '-o', CHAT, TUT + '/proba/chat.swift'], check=True)
def bufer(*x): return subprocess.run([CHAT, 'bufer', BUFER, *x], capture_output=True, text=True).stdout.strip()


class Vlozhenie(Osnova):
    def tearDown(self): self.c.kill(); self.c.wait(); super().tearDown()
    def chat(self, rezhim='norm', *okna, nazvan=NASH, imya='Наш чат'):
        self.c = subprocess.Popen([CHAT, self.d, BUFER, rezhim, *('https://claude.ai/code/' + o for o in okna or (NASH,))], stderr=subprocess.DEVNULL); self.addCleanup(self.c.kill); d = time.time() + 6
        while time.time() < d and not self.log(): time.sleep(0.05)
        bufer('прежний буфер'); self.pusk(KLODIK_CHAT_PID=str(self.c.pid), KLODIK_BUFER=BUFER)
        if nazvan is not None: self.skazhi('chat ' + json.dumps({'id': nazvan, 'imya': imya}, ensure_ascii=False), '?')
    def log(self, k=''):
        try:
            with open(self.d + '/chat.log') as f: return [x for x in f.read().splitlines() if x.startswith(k)]
        except OSError: return []
    def bros(self, *imena):
        for i in imena: open(f'{self.d}/{i}', 'w').close(); self.skazhi(f'bros {self.d}/{i}')
        self.gotovo()
    def gotovo(self): self.zhdi(lambda: self.k()['fajl'] not in ('', 'stavlyu') and not (self.k()['fajl'] == 'vstal' and self.k()['zhdut']), 25, 'ответа о файле')

    def test_svoj(self):
        self.chat('norm', CHUZHOJ, NASH); self.bros('Договор.pdf'); self.assertEqual(self.k()['fajl'], 'vstal'); self.assertEqual(self.log('vstavka'), [f'vstavka {NASH} Договор.pdf | набранный текст']); self.assertEqual(bufer(), 'прежний буфер')
    def test_neskolko(self): self.chat(); self.bros('1.txt', '2.txt', '3.txt'); self.assertEqual(self.k()['fajl'], 'vstal'); self.assertEqual(sorted(','.join(x.split()[2] for x in self.log('vstavka')).split(',')), ['1.txt', '2.txt', '3.txt']); self.assertEqual(bufer(), 'прежний буфер')
    def test_chat_ne_nazvan(self):
        """Никто не назвал главный чат, открыт только чужой: в чат не кладём, файл — в буфере обмена."""
        self.chat('norm', CHUZHOJ, nazvan=None); self.bros('a.txt'); self.assertEqual(self.log('vstavka'), []); self.assertEqual(self.k()['fajl'], 'skopirovan')
    def test_mestnyj_nomer(self): self.chat('norm', CHUZHOJ, nazvan='local_aaaa-bbbb-cccc'); self.bros('a.txt'); self.assertEqual(self.log('vstavka'), []); self.assertTrue(self.k()['fajl'].startswith('ne: Чат не открыт'))
    def test_vstal_pozdno(self):
        """Чат показал файл через 12 с: прежний буфер на месте, «Вставить» второй раз не вставляет."""
        self.chat('medlenno'); self.bros('Отчёт за май.pdf'); self.assertIn('Не вижу файл', self.k()['fajl']); self.assertEqual(bufer(), 'прежний буфер')
        self.zhdi(lambda: self.log('poyavilsya'), 14); self.skazhi('knopka_k vstavit'); self.gotovo(); self.assertEqual((self.k()['fajl'], self.k()['zhdut']), ('vstal', 0)); self.assertEqual(len(self.log('vstavka')), 1, 'файл вставлен дважды'); self.assertEqual(bufer(), 'прежний буфер')
    def test_ne_vzyal(self):
        """Чат молча не взял: буфер цел, повтор вставляет снова."""
        self.chat('molcha'); self.bros('a.txt'); self.assertIn('Не вижу файл', self.k()['fajl']); self.assertEqual(bufer(), 'прежний буфер'); self.skazhi('knopka_k vstavit'); self.zhdi(lambda: len(self.log('vstavka')) == 2); self.gotovo(); self.assertEqual(self.k()['zhdut'], 1)
    def test_otkazal(self):
        """Рядом появилась чужая кнопка или жалоба с именем файла — это не «встал»."""
        for r in ('chuzhaya', 'zhaloba'):
            with self.subTest(r): self.chat(r); self.bros('foto.png'); self.assertTrue(self.k()['fajl'].startswith('ne'), self.k()['fajl']); self.assertEqual(self.k()['zhdut'], 1); self.c.kill(); self.p.kill(); self.p.wait(); os.remove(self.d + '/chat.log')
    def test_miniatyura(self): self.chat('miniatyura'); self.bros('foto.png'); self.assertEqual(self.k()['fajl'], 'vstal'); self.assertEqual(bufer(), 'прежний буфер')


class BezDostupa(Osnova):
    """Доступа к чужим окнам нет: файл в буфере обмена и ясная подсказка про ⌘V. Чужие окна не трогаем, прежний буфер не читаем."""
    def setUp(self): super().setUp(); bufer('прежний буфер'); self.pusk(KLODIK_BEZ_DOSTUPA='1', KLODIK_BUFER=BUFER); self.skazhi('chat ' + json.dumps({'id': NASH, 'imya': 'Наш чат'}, ensure_ascii=False), '?')
    def bros(self, i, est=True):
        if est: open(f'{self.d}/{i}', 'w').close()
        self.skazhi(f'bros {self.d}/{i}'); self.zhdi(lambda: self.k()['fajl'] not in ('', 'stavlyu'), chto='ответа о файле'); return self.k()['fajl']
    def test_skopirovan(self):
        self.assertEqual(self.bros('Договор.pdf'), 'skopirovan'); self.assertEqual(bufer(), 'Договор.pdf'); v = self.skazhi('nadpisi')
        for x in ('Скопировано — для чата «Наш чат»', 'Договор.pdf', 'нажми ⌘V', '[Готово]'): self.assertIn(x, v)
        self.assertNotIn('Вставить', v); self.assertEqual(self.k()['zhdut'], 0); self.assertEqual(self.skazhi('knopka_k ubrat'), 'ок'); self.assertEqual(self.k()['fajl'], ''); self.assertEqual(bufer(), 'Договор.pdf')
    def test_vtoroj(self): self.bros('1.txt'); self.bros('2.txt'); self.zhdi(lambda: bufer() == '2.txt'); self.assertIn('2.txt', self.skazhi('nadpisi'))
    def test_skopiroval_drugoe(self):
        """В буфере уже не наш файл — подсказка «нажми ⌘V» соврала бы, её нет."""
        self.bros('a.txt'); bufer('другое'); self.zhdi(lambda: self.k()['fajl'] == '', 3, 'ухода подсказки'); self.assertEqual(bufer(), 'другое')
    def test_kartinka(self):
        """Картинка из браузера без файла: Клодик сохраняет её сам и кладёт файлом."""
        p = self.d + '/k.png'; import base64
        with open(p, 'wb') as f: f.write(base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='))
        self.skazhi('bros_png ' + p); self.zhdi(lambda: self.k()['fajl'] == 'skopirovan'); self.assertRegex(bufer(), r'^Картинка [\d-]+\.png$')
    def test_ne_goden(self):
        """Файла нет или это папка: причина словами, прежний буфер цел."""
        self.assertIn('не открывается', self.bros('net.txt', est=False)); self.assertEqual(bufer(), 'прежний буфер'); self.skazhi('knopka_k ubrat'); os.mkdir(self.d + '/papka'); self.assertIn('Папку', self.bros('papka', est=False)); self.assertEqual(bufer(), 'прежний буфер')
    def test_na_zvonke(self): self.zv(zvonok=True, mikrofon=True, chat=NASH); self.zhdi(lambda: self.k()['idet']); self.assertEqual(self.bros('a.txt'), 'skopirovan'); self.assertIn('нажми ⌘V', self.skazhi('nadpisi')); self.assertTrue(self.k()['mik']); self.assertEqual(self.prosili('mikrofon') + self.prosili('prervat'), [])


if __name__ == '__main__': unittest.main(argv=[sys.argv[0], *sys.argv[1:]])
