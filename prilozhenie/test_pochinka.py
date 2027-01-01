#!/usr/bin/env python3
"""Починенное: пропавший звонок не «идёт», отмена не кладёт следующий звонок, щелчок в миг соединения не трогает микрофон, облачко малое, уступает дорогу и пропускает щелчки. Окна невидимы, звонок и курсор подставные."""
import json, sys, time, unittest
from test_kanal import Osnova, setUpModule, tearDownModule
DLINNYJ = 'Готово, сайт обновлён, проверено на телефоне и на компьютере. ' * 8


class Propal(Osnova):
    def test_most_propal(self):
        """Команда отвечает только ошибкой, как мост без второго Мака: через 12 с — «Связь пропала», часы стоят, звонок можно закрыть."""
        self.zv(zvonok=True, mikrofon=True, chat='session_nash123456', nachalo=time.time() - 60); self.pusk(); self.zhdi(lambda: self.k()['idet']); self.zv(beda='Другой Мак не на связи: выключен, спит или без интернета.'); n = time.time()
        self.navedi(); time.sleep(7); self.assertEqual(self.skazhi('knopka_k zakryt'), 'не видно')      # на миг не ответил — верим прошлому
        self.zhdi(lambda: 'Закрыть' in self.skazhi('nadpisi') if self.k().get('poteryan') else False, 12, 'что связь пропала'); self.assertGreater(time.time() - n, 10)
        v = self.skazhi('nadpisi'); self.assertIn('Связь пропала', v); self.assertIn('Не вижу звонок', v); self.assertNotIn('Тебя слышно', v); self.assertFalse(self.k()['znaem']); self.assertEqual(self.skazhi('knopka_k mik'), 'не видно')
        self.uberi(); self.assertIn('Связь пропала', self.skazhi('nadpisi')); self.skazhi('oblako'); chasy = self.skazhi('nadpisi').split()[0]; self.assertRegex(chasy, r'^\d\d:\d\d$'); time.sleep(2.2); self.assertEqual(self.skazhi('nadpisi').split()[0], chasy); self.skazhi('esc'); self.navedi()      # часы стоят
        self.skazhi('klik'); self.assertEqual(self.prosili('mikrofon'), []); self.assertEqual(self.skazhi('knopka_k trubka'), 'ок'); self.zhdi(lambda: self.k()['beda'] and not self.k()['delo']); self.assertIn('Другой Мак не на связи', self.skazhi('nadpisi'))
        self.assertEqual(self.skazhi('knopka_k zakryt'), 'ок'); self.assertFalse(self.k()['idet']); self.assertIn('Позвонить', self.skazhi('nadpisi')); self.assertEqual(len(self.prosili('prervat')), 1)      # «Закрыть» команд не шлёт
        self.zv(beda=''); self.zhdi(lambda: self.k()['idet'] and self.k()['znaem'], chto='что звонок снова виден')

    def test_svyaz_vernulas(self):
        self.zv(zvonok=True, mikrofon=True, chat='session_nash123456', nachalo=time.time() - 60); self.pusk(); self.zhdi(lambda: self.k()['idet']); self.zv(beda='Другой Мак не ответил вовремя.'); self.zhdi(lambda: self.k().get('poteryan'), 20)
        self.zv(beda=''); self.zhdi(lambda: not self.k()['poteryan'] and self.k()['znaem']); self.assertNotIn('4', json.loads(self.skazhi('ramki'))); self.skazhi('oblako'); v = self.skazhi('nadpisi'); self.assertNotIn('Закрыть', v); self.assertGreater(v.split()[0], '01:10')


class Otmena(Osnova):
    def otmeni(self, **zv):
        self.zv(medlenno=1.0, **zv); self.pusk(); self.skazhi('chat {"id": "session_nash123456", "imya": "Наш"}', '?'); self.skazhi('klik'); time.sleep(0.3); self.skazhi('klik'); self.assertEqual(self.k()['delo'], 'Отменяю…')
    def drugoj(self, chat): self.zv(beda='', otkaz='', zvonok=True, mikrofon=True, golos=True, chat=chat, nachalo=time.time())

    def test_chuzhoj_zvonok_cel(self):
        """Наш звонок не начался, следом начат звонок в другом чате — его не трогаем."""
        self.otmeni(pozdno='Другой Мак не ответил вовремя.'); self.zhdi(lambda: not self.k()['delo']); time.sleep(3)
        self.drugoj('session_drugoj12345'); time.sleep(8); self.assertEqual(self.prosili('prervat'), [], 'Клодик положил чужой звонок'); self.assertTrue(self.k()['idet'])
    def test_ne_nachalsya_zapreta_net(self):
        """Команда ясно ответила, что звонка нет: и в тот же чат звонить уже можно."""
        self.otmeni(otkaz='Не вижу чата.'); self.zhdi(lambda: not self.k()['delo']); self.drugoj('session_nash123456'); time.sleep(8); self.assertEqual(self.prosili('prervat'), []); self.assertTrue(self.k()['idet'])
    def test_nash_opozdal(self):
        """Команда не знает, чем кончилось, а отменённый звонок всё же соединился — кладём его."""
        self.otmeni(pozdno='Другой Мак не ответил вовремя.'); self.zhdi(lambda: not self.k()['delo']); self.drugoj('cse_nash123456'); self.zhdi(lambda: self.prosili('prervat') and not self.k()['idet'], chto='что опоздавший положен')


class Shchelchok(Osnova):
    def test_v_mig_soedineniya(self):
        for kuda in ('klik', 'knopka_k mik'):
            with self.subTest(kuda):
                self.zv(zvonok=False); self.pusk(); self.skazhi('klik'); self.navedi(); self.zhdi(lambda: self.k()['idet']); self.skazhi(kuda); time.sleep(0.5); self.assertEqual(self.prosili('mikrofon'), []); self.assertTrue(self.k()['mik'])
                time.sleep(1.3); self.skazhi(kuda); self.zhdi(lambda: self.k()['mik'] is False and not self.k()['delo']); self.p.kill(); self.p.wait(); open(self.d + '/zhurnal.txt', 'w').close()


class Doroga(Osnova):
    def ramki(self): return json.loads(self.skazhi('ramki'))
    def oblako(self): return self.ramki()['4']
    def otvet(self, i, t=DLINNYJ):      # первый ответ после запуска — старый, виден второй
        self.skazhi('otvet {"id": "0", "tekst": "старый"}', '?'); self.skazhi('otvet ' + json.dumps({'id': i, 'tekst': t}, ensure_ascii=False), '?')
    def kursor(self, x, y): self.skazhi(f'kursor {x} {y}', '?')
    def zakryvaet(self, x, y): r = self.ramki(); return any(o[0] <= x <= o[0] + o[2] and o[1] <= y <= o[1] + o[3] for o in [self.st()['telo'], r.get('4', [0, 0, -1, -1])])
    def slova_tut(self): o = self.oblako(); return o[0] + 90, o[1] + o[3] / 2      # на словах, вдали от стрелки и кнопок

    def test_oblachko_maloe(self):
        """Две строки крупно, низ на одной линии с Клодиком, через 6 секунд — пусто."""
        self.pusk(); self.otvet('a'); o, t = self.oblako(), self.st()['telo']; self.assertLessEqual(o[3], 80); self.assertAlmostEqual(o[1], t[1], delta=1); self.assertIn('Готово', self.skazhi('nadpisi')); self.zhdi(lambda: '4' not in self.ramki(), 7, 'что слова погасли')

    def test_skvoz(self):
        """Слова щелчок пропускают; под мышью на Клодике раскрываются кнопки — блок ловит. Открытый чат ловит весь."""
        self.pusk(); self.otvet('a'); x, y = self.slova_tut(); self.kursor(x, y); self.assertEqual(self.st().get('lovit'), ''); self.assertEqual(self.skazhi('gde pozvonit'), 'не видно')
        self.navedi(); self.kursor(*self.skazhi('gde pozvonit').split()); self.assertEqual(self.st()['lovit'], 'oblako'); self.uberi(); self.assertEqual(self.st()['lovit'], ''); self.assertEqual(self.skazhi('gde pozvonit'), 'не видно')
        self.skazhi('oblako'); self.kursor(x, y); self.assertEqual(self.st()['lovit'], 'oblako'); self.skazhi('esc'); self.uberi()
        self.zv(zvonok=True, mikrofon=True, chat='session_nash123456', nachalo=time.time()); self.zhdi(lambda: self.k()['idet']); self.assertNotIn('4', self.ramki()); self.navedi(); self.kursor(*self.skazhi('gde mik').split()); self.assertEqual(self.st()['lovit'], 'oblako'); time.sleep(1); self.assertEqual(self.st()['otstup'], 0)      # на звонке не уходит

    def ustupi(self):
        doma = self.st()['telo']; x, y = self.slova_tut(); self.kursor(x, y); time.sleep(0.1); self.assertEqual(self.st()['telo'], doma)
        self.zhdi(lambda: self.st().get('otstup') and self.st()['scenka'] != 'idet' and not self.zakryvaet(x, y), 4, 'что отошёл'); tam = self.st()['telo']; self.assertEqual(tam[1], doma[1]); self.assertGreaterEqual(tam[0], 0)
        time.sleep(2.6); self.assertEqual(self.st()['telo'], tam)      # пока курсор тут, не возвращается
        self.kursor(-9999, -9999); self.zhdi(lambda: self.st()['telo'] == doma and self.st()['scenka'] != 'idet', 6, 'что вернулся'); return doma
    def test_ustupaet(self): self.pusk(); self.otvet('a'); self.ustupi()
    def test_ustupaet_sprava(self):
        """Правый нижний угол."""
        self.pusk(); self.otvet('a'); self.skazhi('tashi 20000 0'); self.zhdi(lambda: self.st()['scenka'] != 'idet', 4)
        with open(self.d + '/mesto.json') as f: m = f.read()
        self.assertGreater(self.ustupi()[0], 600)
        with open(self.d + '/mesto.json') as f: self.assertEqual(f.read(), m)      # своё место не забыл
    def test_ne_ubegaet(self):
        """Идёт к нему самому или к кнопке, несёт файл, проскочил мимо — стоит."""
        self.pusk(); self.otvet('a'); doma = self.st()['telo']; self.assertEqual(self.st().get('otstup'), 0); x, y = self.slova_tut()
        for gde in ((doma[0] + doma[2] / 2, doma[1] + doma[3] / 2), None): self.navedi(); self.kursor(*(gde or self.skazhi('gde pozvonit').split())); time.sleep(1); self.assertEqual(self.st()['telo'], doma); self.kursor(-9999, -9999)
        self.otvet('b')
        self.kursor(x, y); time.sleep(0.15); self.kursor(-9999, -9999); time.sleep(0.6); self.assertEqual(self.st()['telo'], doma)
        self.skazhi('nad 1'); self.kursor(x, y); time.sleep(1); self.assertEqual(self.st()['telo'], doma)
    def test_zvonit_i_sboku(self):
        """Отошёл — его всё равно можно нажать: курсор рядом, он ждёт."""
        self.pusk(); self.otvet('a'); self.kursor(*self.slova_tut()); self.zhdi(lambda: self.st().get('otstup') and self.st()['scenka'] != 'idet', 4); self.navedi(); self.kursor(*self.skazhi('gde pozvonit').split()); time.sleep(2.4); self.assertNotEqual(self.st()['otstup'], 0)
        self.skazhi('klik'); self.zhdi(lambda: self.k()['idet']); self.assertNotEqual(self.st()['otstup'], 0); self.kursor(-9999, -9999); self.zhdi(lambda: self.st()['otstup'] == 0, 5)


if __name__ == '__main__': unittest.main(argv=[sys.argv[0], *sys.argv[1:]])
