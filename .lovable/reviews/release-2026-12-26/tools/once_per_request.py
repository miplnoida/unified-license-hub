import csv,re,sys
csv.field_size_limit(10**8)
F={r['proname']:r for r in csv.DictReader(open('fn.csv'))}
def close(s,i):
    d=0;q=False
    while i<len(s):
        c=s[i]
        if c=="'": q=not q
        elif not q:
            if c=='(':d+=1
            elif c==')':
                d-=1
                if d==0:return i
        i+=1
CONST=re.compile(r"""^(?:\s|,|auth\.uid\(\)|\(\s*SELECT auth\.uid\(\) AS uid\)|'(?:[^']|'')*'|::[a-z_ ]+(?:\[\])?|ARRAY\[|\]|NULL|true|false|\d+)*$""")
CALL=re.compile(r"(?<![\w.])(public\.)?([a-z_][a-z0-9_]*)\(")
def wrap(s):
    if not s: return s,0
    out=[];i=0;n=0
    while i<len(s):
        if s[i]=="'":
            j=i+1
            while s[j]!="'" or s[j:j+2]=="''": j+=2 if s[j:j+2]=="''" else 1
            out.append(s[i:j+1]); i=j+1; continue
        if s.startswith('auth.uid()',i) or s.startswith('auth.role()',i) or s.startswith('auth.jwt()',i):
            t=re.match(r'auth\.(\w+)\(\)',s[i:]); prev=''.join(out)[-12:]
            if prev.rstrip().endswith('SELECT'): out.append(t[0])
            else: out.append('( SELECT %s AS %s)'%(t[0],t[1])); n+=1
            i+=len(t[0]); continue
        m=CALL.match(s,i)
        if m and (i==0 or not re.match(r'[\w.]',s[i-1])):
            f=F.get(m[2]); e=close(s,m.end()-1)
            if f and f['vol']=='f' and f['srf']=='f' and CONST.match(s[m.end():e]):
                call=s[i:e+1]; prev=''.join(out)[-12:].rstrip()
                if prev.endswith('SELECT') or prev.endswith('FROM'): out.append(call)
                else:
                    w='( SELECT %s AS %s)'%(call,m[2])
                    if f['ret'].endswith('[]'): w='(%s)::%s'%(w,f['ret'])
                    out.append(w); n+=1
                i=e+1; continue
        out.append(s[i]); i+=1
    return ''.join(out),n
def scoped(s):
    # "All records" and "no permission" are settled once per request; only the narrower scopes look at the row.
    if not s: return s
    out='';i=0
    for m in list(re.finditer(r'(?<![\w.])has_scoped_permission\(',s)):
        if m.start()<i: continue
        e=close(s,m.end()-1); args=s[m.end():e]; h=re.match(r"\s*(auth\.uid\(\)), ('[a-z_]+'::text), ('[a-z_]+'::text), ",args)
        if not h or CONST.match(args): continue
        n=4 if cnt(args)==7 else 3
        head=f'{h[1]}, {h[2]}, {h[3]}'
        out+=s[i:m.start()]+f'(has_scoped_permission({head}, '+', '.join(['NULL::uuid']*n)+f') OR (has_permission({head}) AND {s[m.start():e+1]}))'; i=e+1
    s=out+s[i:]
    def one(m):
        k,c=m[1],m[2]
        return (f'(({c} IS NOT NULL) AND (( SELECT {k}_read_all(( SELECT auth.uid() AS uid)) AS {k}_read_all) OR '
                f'({c} = ANY (( SELECT {k}_readable_ids(( SELECT auth.uid() AS uid)) AS {k}_readable_ids)::uuid[]))))')
    return re.sub(r'(?<![\w.])can_read_(licensee|license)\(auth\.uid\(\), ([a-z_.]+)\)',one,s)
def cnt(a):
    d=0;q=False;n=1
    for c in a:
        if c=="'":q=not q
        elif not q:
            if c in '([':d+=1
            elif c in ')]':d-=1
            elif c==',' and d==0:n+=1
    return n
if __name__=='__main__':
    skip=re.compile(r'^(aml|supervisory|sup_|entity_risk|cert|rc1_)')
    L=[];tot=0;sk=0
    def q(x): return '"'+x.replace('"','""')+'"'
    for r in csv.DictReader(open('pol.csv')):
        if skip.match(r['tablename']): sk+=1; continue
        a,n1=wrap(scoped(r['qual'])); b,n2=wrap(r['with_check'])
        n1=n1 or a!=r['qual']; n2=n2 or b!=r['with_check']
        if n1 or n2:
            tot+=1; st=f'ALTER POLICY {q(r["policyname"])} ON public.{q(r["tablename"])}'
            if n1: st+=f'\n  USING ({a})'
            if n2: st+=f'\n  WITH CHECK ({b})'
            L.append(st+';')
    print(tot,'changed; skipped tables policies',sk,file=sys.stderr); print('\n'.join(L))
