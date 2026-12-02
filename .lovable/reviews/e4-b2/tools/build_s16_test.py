#!/usr/bin/env python3
"""Builds ONE cancelled statement that measures every S16 routine and read rule before and after the
proposal. The proposal is rebuilt inside the database from the LIVE definitions (whitespace-tolerant
wraps), and each rebuilt text must match the md5 of the statement in the proposal file, so the tested
text is byte-identical to sql/v5/s16-institution-access-integrity.sql; a mismatch is reported, not run."""
import re, hashlib
D = '.lovable/reviews/e4-b2/sql/v5/'
def split(sql):
    out, cur, i, n = [], [], 0, len(sql)
    while i < n:
        c = sql[i]
        if sql.startswith('--', i):
            j = sql.find('\n', i); j = n if j < 0 else j; cur.append(sql[i:j]); i = j; continue
        if c == "'":
            j = i + 1
            while j < n:
                if sql[j] == "'":
                    if j + 1 < n and sql[j + 1] == "'": j += 2; continue
                    break
                j += 1
            cur.append(sql[i:j + 1]); i = j + 1; continue
        if c == '$':
            m = re.match(r'\$[A-Za-z_]*\$', sql[i:])
            if m:
                tag = m.group(0); j = sql.find(tag, i + len(tag)); cur.append(sql[i:j + len(tag)]); i = j + len(tag); continue
        if c == ';': out.append(''.join(cur)); cur = []; i += 1; continue
        cur.append(c); i += 1
    out.append(''.join(cur)); return out
def load(path):
    f, p = {}, {}
    for s in split(open(path).read()):
        k = s.find('CREATE OR REPLACE FUNCTION public.')
        if k >= 0:
            b = s[k:].strip(); f[re.match(r'CREATE OR REPLACE FUNCTION public\.(\w+)', b).group(1)] = b; continue
        k = s.find('ALTER POLICY "')
        if k >= 0:
            b = s[k:].strip(); m = re.match(r'ALTER POLICY "([^"]+)" ON public\.(\w+) USING \(', b); p[(m.group(1), m.group(2))] = (b, b[m.end():-1])
    return f, p
old, pold = load(D + 's16-institution-access-integrity.rollback.sql')
new, pnew = load(D + 's16-institution-access-integrity.sql')
FN = re.compile(r'\) AND public\.entity_(link|membership)_current\(([^()]*)\)')
def rx(c): return re.sub(r'\s+', r'\\s+', re.sub(r'([.()\[\]*+?|^$\\{}])', r'\\\1', c))
def specs_for(o, n, name):
    specs, t = [], n
    while True:
        m = FN.search(t)
        if not m: break
        depth, i = 0, m.start()
        while True:                                  # matching '(' of the wrapper
            if t[i] == ')': depth += 1
            elif t[i] == '(':
                depth -= 1
                if depth == 0: break
            i -= 1
        cond = t[i + 1:m.start()]; kind = 'L' if m.group(1) == 'link' else 'M'
        cols = ['is_active', 'start_date', 'end_date'] if kind == 'L' else ['status', 'effective_from', 'effective_to']
        a = m.group(2).split(',')[0].strip()[:-len(cols[0])]
        assert m.group(2) == ', '.join(a + c for c in cols), (name, m.group(2))
        specs.append((kind, a, ' '.join(cond.split()), m.group(0)[1:])); t = t[:i] + cond + t[m.end():]
    assert t == o, name
    t = o                                            # replay exactly what the database will do
    for kind, a, cond, suffix in specs:              # textual order, first match each time
        pat = rx(cond); assert re.search(pat, t), (name, cond)
        t = re.sub(pat, lambda mm: '(' + mm.group(0) + ')' + suffix, t, count=1)
    assert t == n, name
    return [f'{k}|{a}|{c}' for k, a, c, _ in specs]
def repl_for(o, n, name):
    i = 0
    while o[i] == n[i]: i += 1
    j = 0
    while o[-1 - j] == n[-1 - j] and j < min(len(o), len(n)) - i: j += 1
    while True:
        a, b = o[i:len(o) - j], n[i:len(n) - j]
        if a.strip() and len(re.findall(rx(' '.join(a.split())), o)) == 1 and '\n' not in b.strip(): break
        i -= 1
    a1 = ' '.join(a.split()); t = re.sub(rx(a1), lambda mm: b.strip() if a == a.strip() else b, o, count=1)
    if t != n:                                       # keep surrounding whitespace out of the pair
        a, b = a.strip(), b.strip(); t = re.sub(rx(a1), lambda mm: b, o, count=1)
    assert t == n, name
    return [f'R||{a1}=>{b.strip()}']
k = 0
def q(s):
    global k; k += 1; t = f'$c{k}$'; assert t not in s; return t + s + t
L = []
for n in sorted(old):
    sp = specs_for(old[n], new[n], n)
    L.append(f"  bad := bad || pg_temp.s16f('{n}', '{hashlib.md5(new[n].encode()).hexdigest()}', ARRAY[{', '.join(q(s) for s in sp)}]);")
for key in pnew:
    sp = repl_for(pold[key][1], pnew[key][1], key)
    L.append(f"  bad := bad || pg_temp.s16p('{key[0]}', '{key[1]}', '{hashlib.md5(pnew[key][0].encode()).hexdigest()}', ARRAY[{', '.join(q(s) for s in sp)}]);")
t = open('.lovable/reviews/e4-b2/tests/s16-matrix.plpgsql').read()
pre = t.split('--BODY', 1)[0].split('--DECLARE', 1)[1]; body = t.split('--BODY', 1)[1]
sql = ("DO $harness$\nDECLARE res text := ''; bad text := '';" + pre + "BEGIN\n  SET LOCAL lock_timeout = '3s';\n"
       + body.replace('--APPLY', '\n'.join(L)) + "  RAISE EXCEPTION 'ROLLED BACK. %', res;\nEND $harness$;\n")
open('/tmp/s16/run.sql', 'w').write(sql)
print('functions', len(old), 'rules', len(pnew), 'bytes', len(sql))
