"""Applies recorded results to the master certification workbook. Never downgrades a PASS except through an explicit, recorded 'corrections' entry; keeps sheets, IDs and formulas."""
import json, glob, openpyxl, collections, sys
P='/mnt/documents/OLRAS_Master_Certification-E3.xlsx'
wb=openpyxl.load_workbook(P)
tc=wb['Test Cases']; jr=wb['Journeys']; df=wb['New Defects']; ev=wb['Evidence']
rows={r[0].value:r for r in tc.iter_rows(min_row=2) if r[0].value}
jrows={r[0].value:r for r in jr.iter_rows(min_row=2) if r[0].value}
drows={r[0].value:r for r in df.iter_rows(min_row=2) if r[0].value}
erows={r[0].value:r for r in ev.iter_rows(min_row=2) if r[0].value}
def first_empty(ws):
    n=1
    for r in ws.iter_rows(min_row=2):
        if r[0].value: n=r[0].row
    return n+1
for f in sorted(glob.glob('.lovable/reviews/workbook/batch-*.json')):
    b=json.load(open(f))
    for tid,(st,actual,evid,gap) in b.get('tests',{}).items():
        r=rows.get(tid)
        if not r: print('UNKNOWN TEST',tid); continue
        if r[7].value=='PASS' and st!='PASS': continue
        r[7].value=st; r[8].value=actual; r[9].value=evid; r[10].value='Agent (E3)'; r[12].value=gap or None; r[13].value=b['date']
    for tid,(st,actual,evid,gap) in b.get('corrections',{}).items():
        r=rows[tid]; r[7].value=st; r[8].value=actual; r[9].value=evid; r[10].value='Agent (E3)'; r[12].value=gap or None; r[13].value=b['date']
    for jid,(st,actual,evid,gap) in b.get('journeys',{}).items():
        r=jrows[jid]; r[6].value=st; r[7].value=actual; r[8].value=evid; r[9].value='Agent (E3)'; r[11].value=gap or None
    for d in b.get('defects',[]):
        r=drows.get(d[0])
        if not r:
            n=first_empty(df); r=df[n]; drows[d[0]]=r
        for i,v in enumerate(d): r[i].value=v
    for did,st in b.get('defect_status',{}).items():
        drows[did][7].value=st
    for e in b.get('evidence',[]):
        r=erows.get(e[0])
        if not r:
            n=first_empty(ev); r=[ev.cell(row=n,column=c) for c in range(1,13)]; erows[e[0]]=r
        for i,v in enumerate(e): r[i].value=v
wb.save(P)
print('tests',collections.Counter(str(r[7].value) for r in rows.values()))
print('journeys',collections.Counter(str(r[6].value) for r in jrows.values()))
print('defects',len(drows),'evidence',len(erows))
