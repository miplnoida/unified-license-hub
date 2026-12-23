import requests,os,time,json,sys,hashlib
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
names=json.loads(os.popen("""lovable supabase query "select email e, user_type t from profiles where email like '%@mishainfotech.com' order by 1" """).read())
out={}; 
only=sys.argv[2].split(",") if len(sys.argv)>2 else None
for row in names:
    if only and row["e"].split("@")[0] not in only: continue
    r=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":row["e"],"password":os.environ["CERT_V2_DEFAULT_PASSWORD"]},timeout=30)
    if r.status_code!=200: continue
    h={"apikey":KEY,"Authorization":"Bearer "+r.json()["access_token"]}
    rec={"type":row["t"]}; t=time.time()
    for tb in ["fp_individuals","fp_assessments","fp_findings","fp_conditions"]:
        x=requests.get(SB+"/rest/v1/"+tb+"?select=id&order=id",headers=h,timeout=60)
        ids=[i["id"] for i in x.json()] if x.status_code==200 else ["ERR",x.status_code]
        rec[tb]=[len(ids),hashlib.sha1(",".join(map(str,ids)).encode()).hexdigest()[:12]]
    m=requests.post(SB+"/rest/v1/rpc/fp_dashboard_metrics",headers={**h,"Content-Type":"application/json"},json={},timeout=60); rec["metrics"]=m.text if m.status_code==200 else m.status_code
    rec["secs"]=round(time.time()-t,2); out[row["e"]]=rec
json.dump(out,open(sys.argv[1],"w"),indent=0)
print("accounts:",len(out),"with rows:",sum(1 for v in out.values() if v["fp_individuals"][0]>0),"by type:",{t:sum(1 for v in out.values() if v["type"]==t) for t in set(v["type"] for v in out.values())})
print("slowest:",sorted(((v["secs"],k) for k,v in out.items()),reverse=True)[:4],"median secs:",sorted(v["secs"] for v in out.values())[len(out)//2])
