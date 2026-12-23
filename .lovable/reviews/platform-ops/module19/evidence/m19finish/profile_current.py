import json,os,time,requests
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
reqs=json.load(open(__file__.rsplit('/',1)[0]+'/reqs.json'))
for a in ["prudential_analyst","licensing_supervisor","auditor"]:
    tok=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":a+"@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]}).json()["access_token"]
    h={"apikey":KEY,"Authorization":"Bearer "+tok,"Content-Type":"application/json"}
    res=[]
    for m,u,b in reqs:
        t=time.time(); r=requests.request(m,u,headers=h,data=b,timeout=60); res.append((round(time.time()-t,2),r.status_code,u.split("/rest/v1/")[-1][:90],(r.text[:110] if r.status_code>=500 else "")))
    res.sort(reverse=True); print(a,"total",round(sum(x[0] for x in res),1))
    for x in res[:9]: print("  ",x)
