#!/usr/bin/env python3
"""Builds ONE statement that creates every package statement, runs a test body and then cancels
everything (RAISE EXCEPTION), so nothing is kept. Usage:
  build_harness.py --tests tests/x.plpgsql --out /tmp/x.sql file1.sql file2.sql ...
The test file has a '--DECLARE' section and a '--BODY' section."""
import sys, re, argparse

def split(sql):
    out, cur, i, n = [], [], 0, len(sql)
    while i < n:
        c = sql[i]
        if sql.startswith('--', i):
            j = sql.find('\n', i); j = n if j < 0 else j
            cur.append(sql[i:j]); i = j; continue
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
                tag = m.group(0); j = sql.find(tag, i + len(tag))
                if j < 0: raise SystemExit('unterminated ' + tag)
                cur.append(sql[i:j + len(tag)]); i = j + len(tag); continue
        if c == ';':
            out.append(''.join(cur)); cur = []; i += 1; continue
        cur.append(c); i += 1
    out.append(''.join(cur))
    res = []
    for s in out:
        body = '\n'.join(l for l in s.splitlines() if not l.strip().startswith('--')).strip()
        if body: res.append(body)  # comment-only lines are left out; the compiled logic is identical
    return res

ap = argparse.ArgumentParser(); ap.add_argument('--tests'); ap.add_argument('--out'); ap.add_argument('files', nargs='*')
a = ap.parse_args()
t = open(a.tests).read()
decl = t.split('--DECLARE', 1)[1].split('--BODY', 1)[0]
body = t.split('--BODY', 1)[1]
parts, k, counts = [], 0, []
for spec in a.files:
    # 'file' takes every statement; 'file::REGEX' takes only the statements matching REGEX.
    f, _, rx = spec.partition('::')
    st = split(open(f).read()); total = len(st)
    if rx: st = [s for s in st if re.search(rx, s)]
    counts.append((f.split('/')[-1], f'{len(st)} of {total}'))
    for s in st:
        tag = f'$h{k}$'; assert tag not in s
        parts.append(f"  EXECUTE {tag}\n{s}\n{tag};")
        k += 1
summary = ', '.join(f'{f}={c}' for f, c in counts)
open(a.out, 'w').write("DO $harness$\nDECLARE res text := '';\n" + decl + "\nBEGIN\n  SET LOCAL lock_timeout = '3s';\n" + '\n'.join(parts)
    + f"\n  res := 'compiled {k} statements ({summary})';\n" + body + "\n  RAISE EXCEPTION 'ROLLED BACK. %', res;\nEND $harness$;\n")
print('statements', k, summary)
