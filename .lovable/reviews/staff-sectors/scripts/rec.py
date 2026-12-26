import json,os,sys,shutil,datetime
P="/dev-server/.lovable/reviews/staff-sectors/results.json"
def rec(cid,status,evidence,shots=()):
    d=json.load(open(P)) if os.path.exists(P) else {}
    os.makedirs(os.path.dirname(P)+"/evidence",exist_ok=True)
    for s in shots:
        src=f"/tmp/ss/shots/{s}.png"
        if os.path.exists(src): shutil.copy(src,os.path.dirname(P)+"/evidence/")
    d[cid]={"status":status,"evidence":evidence,"shots":[s+".png" for s in shots],"at":datetime.datetime.utcnow().strftime("%Y-%m-%d %H:%M UTC")}
    json.dump(d,open(P,"w"),indent=1,sort_keys=True); print("REC",cid,status)
