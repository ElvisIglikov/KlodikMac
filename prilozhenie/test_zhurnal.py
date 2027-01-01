#!/usr/bin/env python3
"""zhurnal.py: чем занят Claude Code и что ответил — по выдуманному журналу. Настоящие журналы не читает, Клодика не запускает."""
import importlib.util, json, os, tempfile, time, unittest
s = importlib.util.spec_from_file_location('zhurnal', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'zhurnal.py')); Z = importlib.util.module_from_spec(s); s.loader.exec_module(Z)


def chelovek(t): return {'type': 'user', 'message': {'role': 'user', 'content': t}}
def claude(t='', zovet=None, id='m1', **x):
    c = ([{'type': 'text', 'text': t}] if t else []) + ([{'type': 'tool_use', 'name': zovet, 'input': {}}] if zovet else [])
    return {'type': 'assistant', 'message': {'id': id, 'role': 'assistant', 'stop_reason': 'tool_use' if zovet else 'end_turn', 'content': c}, **x}


class Zhurnal(unittest.TestCase):
    def setUp(self): self.t = tempfile.TemporaryDirectory(); self.f = self.t.name + '/chat.jsonl'
    def tearDown(self): self.t.cleanup()
    def pishi(self, *l):
        with open(self.f, 'a') as h: h.write(''.join(json.dumps(x, ensure_ascii=False) + '\n' for x in l))
        return self.f

    def test_hod(self):
        self.assertEqual(Z.hod(self.pishi(chelovek('Привет'))), 'dumaet'); self.assertEqual(Z.hod(self.pishi(claude(zovet='Read'))), 'chitaet')
        self.assertEqual(Z.hod(self.pishi(claude(zovet='Bash'))), 'pishet'); self.assertEqual(Z.hod(self.pishi(claude('Готово.'))), 'pokoj')
    def test_staryj_i_pustoj(self):
        self.pishi(chelovek('Привет')); os.utime(self.f, (time.time() - 5000,) * 2); self.assertEqual(Z.hod(self.f), 'pokoj'); self.assertEqual(Z.hod(None), 'pokoj'); self.assertIsNone(Z.otvet(None))
        with open(self.f, 'w') as h: h.write('не json\n[1]\n{"type": "drugoe", "message": null}\n')
        self.assertEqual(Z.hod(self.f), 'pokoj'); self.assertIsNone(Z.otvet(self.f))
    def test_otvet(self):
        self.pishi(chelovek('Как дела?'), claude('## Итог\n**Всё** [готово](https://a.b/c).', id='a')); self.assertEqual(Z.otvet(self.f), {'id': 'a', 'tekst': 'Итог Всё готово.'})
        self.pishi(claude('Смотрю.', zovet='Read', id='b'), claude('Помощник', id='c', isSidechain=True), claude('Сеть', id='d', isApiErrorMessage=True)); self.assertEqual(Z.otvet(self.f)['id'], 'a')
        self.pishi(claude('Фраза про погоду. ' * 60, id='e')); o = Z.otvet(self.f); self.assertEqual(o['id'], 'e'); self.assertLessEqual(len(o['tekst']), Z.KOROTKO); self.assertTrue(o['tekst'].endswith('.'))
    def test_drugoj_zhurnal(self):
        self.pishi(claude('Первый', id='a')); self.assertEqual(Z.otvet(self.f)['tekst'], 'Первый'); self.f = self.t.name + '/novyj.jsonl'; self.pishi(chelovek('Привет')); self.assertIsNone(Z.otvet(self.f))


if __name__ == '__main__': unittest.main()
