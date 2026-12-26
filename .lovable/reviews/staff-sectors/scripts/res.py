"""One result row per case. res.add(id, result, evidence, note)"""
import json,os
F="/dev-server/.lovable/reviews/staff-sectors/results.json"
def load(): return json.load(open(F)) if os.path.exists(F) else {}
def add(i,r,ev,note=""):
    d=load(); d[i]={"result":r,"evidence":ev,"note":note}; json.dump(d,open(F,"w"),indent=1,sort_keys=True); md(d)
def md(d):
    o=["# Case results - isolated draft, 24 Dec 2026","","Kept apart from the historical workbook results and from any main-app verification. PASS means every criterion was shown on screen, read back and its refusals checked in this draft.",""]
    for t,k in(("Functional scenarios",lambda i:i[0]=="S"),("Master regression",lambda i:i[0]=="T" and not i.startswith("T01-04")),("Supplementary",lambda i:i[0] in "WRDCE"),("Background access",lambda i:i[0]=="B"),("Policy governance (T01-04, outside the 63)",lambda i:i.startswith("T01-04"))):
        ks=sorted((i for i in d if k(i)),key=lambda i:(i if i[0]!="S" else f"S{int(i[1:]):02d}")); p=sum(d[i]["result"]=="PASS" for i in ks); o+=[f"## {t}: {p} PASS of {len(ks)} recorded","","| Case | Result | Evidence | Note |","|---|---|---|---|"]+[f"| {i} | {d[i]['result']} | {d[i]['evidence']} | {d[i]['note']} |" for i in ks]+[""]
    open(F.replace(".json",".md"),"w").write("\n".join(o))
