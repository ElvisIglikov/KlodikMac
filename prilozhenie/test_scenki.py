#!/usr/bin/env python3
"""Сценки: чем занят — то и показывает, на звонке спокоен, за краем экрана возвращается шагом, размер текста помнит. Окна невидимы, звонок подставной."""
import json, os, sys, time, unittest
import test_kanal as K
from test_kanal import setUpModule, tearDownModule


class Scenki(unittest.TestCase):
    setUp, tearDown, skazhi, st, k, zhdi, zv, slova, pusk = (K.__dict__[next(n for n, c in vars(K).items() if isinstance(c, type) and issubclass(c, unittest.TestCase))].__dict__[x] for x in ('setUp', 'tearDown', 'skazhi', 'st', 'k', 'zhdi', 'zv', 'slova', 'pusk'))
    def sc(self): return self.st()['scenka']

    def test_rabota(self):
        self.pusk(); self.assertEqual(self.sc(), ''); r = self.st()['telo'][3]
        self.skazhi('pishet', '?'); self.assertIn(self.sc(), ('nout', 'pishet')); self.assertGreater(self.st()['telo'][3], r)      # за работой крупнее
        self.skazhi('chitaet', '?'); self.assertEqual(self.sc(), 'chitaet'); self.skazhi('dumaet', '?'); self.assertEqual(self.sc(), 'reshaet')
        self.skazhi('pokoj', '?'); self.assertEqual(self.sc(), ''); self.assertEqual(self.st()['telo'][3], r)
    def test_zvonok_spokojnyj(self):
        self.pusk(); self.skazhi('pishet', '?'); self.skazhi('klik'); self.zhdi(lambda: self.k()['idet'], chto='звонка'); self.zhdi(lambda: self.sc() == '', chto='спокойного лица')
        self.skazhi('pishet', '?'); self.assertEqual(self.sc(), '')
    def test_dozvon(self):
        self.pusk(); self.skazhi('klik'); self.assertIn(self.sc(), ('zvonit', ''))
    def test_fajl(self):
        self.pusk(); self.skazhi('nad 1'); self.assertEqual(self.sc(), 'lovit'); self.skazhi('nad 0'); self.assertEqual(self.sc(), '')
    def test_gotovo_odin_raz(self):
        self.pusk(); self.skazhi('otvet {"id": "a", "tekst": "Старый"}', 'otvet {"id": "b", "tekst": "Новый"}', '?'); self.assertEqual(self.sc(), 'gotovo'); time.sleep(1.3); self.assertEqual(self.sc(), '')
    def test_za_kraem(self):
        self.pusk(); self.skazhi('tashi 300 200'); t = self.st()['telo']; self.assertEqual(self.sc(), ''); self.skazhi('tashi -4000 0'); self.assertEqual(self.sc(), 'idet')
        self.zhdi(lambda: self.sc() == '', chto='возвращения'); self.assertGreaterEqual(self.st()['telo'][0], t[0] - 4001); e = self.st()['telo']; time.sleep(0.4); self.assertEqual(self.st()['telo'], e)
    def test_bez_dvizheniya(self):
        self.pusk(); self.skazhi('pravaya'); self.skazhi('knopka vid'); self.skazhi('knopka tiho'); self.skazhi('esc'); self.skazhi('pishet', '?'); self.assertIn(self.sc(), ('nout', 'pishet')); self.assertTrue(self.st()['tiho'])
    def test_razmer_teksta(self):
        self.pusk(); self.skazhi('bukvy 1'); n = json.load(open(self.d + '/nastrojki.json')); self.assertEqual(n['bukvy'], 34)


if __name__ == '__main__': unittest.main(argv=[sys.argv[0], *sys.argv[1:]])
