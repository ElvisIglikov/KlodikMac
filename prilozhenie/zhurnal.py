#!/usr/bin/env python3
"""Чем занят Claude Code на этом Маке → лицо Клодика. Служба local.klodik.zhurnal, ставит ustanovit.sh.
Читает конец самого свежего журнала Claude Code (~/.claude/projects) и передаёт Клодику одно слово — думает, читает, пишет, ждёт — и начало последнего ответа.
Всё остаётся на этом Маке: в сеть ничего не идёт, на диск ничего не пишется, журналы только читаются. Клодик не запущен — тихо ждёт."""
import glob, json, os, re, socket, time
ZHURNALY = os.environ.get('KLODIK_ZHURNALY') or os.path.expanduser('~/.claude/projects')
SVYAZ = os.environ.get('KLODIK_SVYAZ') or os.path.expanduser('~/Library/Application Support/Klodik/svjaz.sock')
CHTENIE = {'Read', 'Grep', 'Glob', 'LS', 'WebFetch', 'WebSearch', 'NotebookRead'}   # этими Claude читает, остальными — работает
SHAG, POISK, PULS, HVOST, ZABYT, KOROTKO = 0.35, 3, 15, 131072, 900, 400   # секунды, секунды, секунды, байты, секунды, знаки


def svezhij(bylo={}):
    """Самый свежий журнал; ищем заново раз в POISK секунд. Журналы помощников лежат глубже и сюда не попадают."""
    if time.monotonic() - bylo.get('t', -99) < POISK: return bylo['v']
    put, kogda = None, 0
    for f in glob.glob(os.path.join(ZHURNALY, '*', '*.jsonl')):
        try: m = os.stat(f).st_mtime
        except OSError: continue
        if m > kogda: put, kogda = f, m
    bylo.update(t=time.monotonic(), v=put); return put


def hvost(put):
    with open(put, 'rb') as f: f.seek(max(0, os.fstat(f.fileno()).st_size - HVOST)); return f.read().split(b'\n')


def hod(put, bylo={}):
    """Ход чата по концу журнала: 'dumaet' | 'chitaet' | 'pishet' (работает инструментом) | 'pokoj' (сдал и ждёт). Журнал не менялся — прежний ответ."""
    try: st = os.stat(put)
    except (OSError, TypeError): return 'pokoj'
    if time.time() - st.st_mtime > ZABYT: return 'pokoj'
    if bylo.get('k') == (put, st.st_size): return bylo['v']
    v = None
    for s in reversed(hvost(put)):
        try: d = json.loads(s)
        except ValueError: continue
        if not isinstance(d, dict): continue
        t, m = d.get('type'), d.get('message') if isinstance(d.get('message'), dict) else {}
        if t == 'system' and d.get('subtype') in ('stop_hook_summary', 'turn_duration'): v = 'pokoj'
        elif t in ('user', 'assistant') and not d.get('isSidechain'):
            c = m.get('content'); zovet = {x.get('name') for x in c if isinstance(x, dict) and x.get('type') == 'tool_use'} if isinstance(c, list) else set()
            v = 'pokoj' if t == 'assistant' and m.get('stop_reason') == 'end_turn' else 'dumaet' if not zovet else 'chitaet' if zovet <= CHTENIE else 'pishet'
        if v: break
    bylo.update(k=(put, st.st_size), v=v or 'pokoj'); return bylo['v']


def korotko(t):
    """Первые фразы ответа без разметки, до KOROTKO знаков."""
    t = re.sub(r'```.*?(```|$)', ' ', t, flags=re.S); t = re.sub(r'!?\[([^\]]*)\]\([^)]*\)', r'\1', t); t = re.sub(r'(?m)^\s*(#+|[-*•>]|\|)\s*|[*`]+|\|', ' ', t); t = re.sub(r'\s+', ' ', t).strip()
    if len(t) <= KOROTKO: return t
    t = t[:KOROTKO]; i = max(t.rfind(x) for x in ('. ', '! ', '? ')); return t[:i + 1] if i > KOROTKO // 3 else t.rsplit(' ', 1)[0] + '…'


def otvet(put, bylo={}):
    """Последний ответ человеку: не вызовы инструментов и не ошибки сети. Журнал не менялся — прежний."""
    try: k = (put, os.stat(put).st_size)
    except (OSError, TypeError): return None
    if bylo.get('k') == k: return bylo.get('v')
    if bylo.get('k', (None,))[0] != put: bylo.pop('v', None)
    bylo['k'] = k
    for s in reversed(hvost(put)):
        try: d = json.loads(s)
        except ValueError: continue
        if not isinstance(d, dict) or d.get('type') != 'assistant' or d.get('isSidechain') or d.get('isApiErrorMessage') or not isinstance(d.get('message'), dict): continue
        m = d['message']
        if m.get('stop_reason') in (None, 'tool_use', 'pause_turn'): continue
        t = korotko('\n'.join(x.get('text', '') for x in m.get('content') or [] if isinstance(x, dict) and x.get('type') == 'text'))
        if re.search(r'\w', t): bylo['v'] = {'id': str(m.get('id') or d.get('uuid') or k[1]), 'tekst': t}; break
    return bylo.get('v')


def seans():
    """Одна связь с Клодиком, пока он не закроется."""
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(5); s.connect(SVYAZ); bylo, kogda, slova = None, 0.0, None
        while True:
            p = svezhij(); v, o, t = hod(p), otvet(p), time.monotonic()
            if o and o != slova: slova = o; s.sendall(f'otvet {json.dumps(o, ensure_ascii=False)}\n'.encode())
            if v != bylo or t - kogda > PULS: s.sendall(v.encode() + b'\n'); bylo, kogda = v, t
            time.sleep(SHAG)


if __name__ == '__main__':
    while True:
        try: seans()
        except OSError: time.sleep(5)
