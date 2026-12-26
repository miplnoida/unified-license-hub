"""Checks the guide case files against the workbook and CASE_FORMAT.md."""
import json, sys, re, os, openpyxl
D='.lovable/reviews/manual-guide/cases'
wb=openpyxl.load_workbook('/mnt/documents/OLRAS_Master_Certification-E3_v26.xlsx',read_only=True)
ids=[]
for ws in wb:
    if ws.title=='Test Cases':
        for r in ws.iter_rows(values_only=True):
            for v in r:
                if isinstance(v,str) and re.fullmatch(r'T\d\d-\d\d-[A-Z]',v.strip()): ids.append(v.strip()); break
mods=sys.argv[1:] or sorted({i[1:3] for i in ids}); n=0
def bad(i,m):
    global n; n+=1; print(i,m)
for m in mods:
    want=[i for i in ids if i[1:3]==m]; p=f'{D}/{m}.json'
    if not os.path.exists(p): bad(m,'file missing'); continue
    d=json.load(open(p)); got=[c['id'] for c in d]
    if got!=want: bad(m,f'ids differ: missing {set(want)-set(got)} extra {set(got)-set(want)}')
    for c in d:
        s=json.dumps(c,ensure_ascii=False); i=c['id']
        if c['run'] not in('RUN','HOLD'): bad(i,'run'); continue
        if c['run']=='HOLD':
            if not c.get('hold_reason'): bad(i,'no hold reason')
            continue
        if len(c['steps'])<3: bad(i,'fewer than 3 steps')
        if not c['login']: bad(i,'no login')
        if not c.get('values') and not c.get('no_values_reason'): bad(i,'no values and no reason')
        for k in('expect','not_ok'):
            if not c.get(k): bad(i,'no '+k)
        if re.search(r'Expected result not shown|fill values|\bas -[ABC]\b',s,re.I): bad(i,'vague wording')
        if any(re.fullmatch(r'T\d\d-\d\d(-[A-Z])? (is )?done\.?',b) for b in c.get('before',[])): bad(i,'before names only a case')
        for l,v in c.get('values',[]):
            if re.search(r'\b(test|dummy|demo|fictional|lorem)\b',str(v),re.I) : bad(i,f'banned word in value: {v}')
        for v in re.findall(r'(?i)password[^.]{0,30}(?:is|:) \S*\d\S*',s): bad(i,'possible password')
print('problems',n)
