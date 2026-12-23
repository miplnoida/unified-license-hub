import json,os,time,requests,statistics,sys
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
acct=sys.argv[1] if len(sys.argv)>1 else "licensing_supervisor"
r=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":acct+"@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]},timeout=30); tok=r.json()["access_token"]
h={"apikey":KEY,"Authorization":"Bearer "+tok,"Content-Type":"application/json"}
reqs=json.load(open("/tmp/browser/m19live/reqs.json")); s=requests.Session()
s.get(SB+"/rest/v1/sectors?select=id&limit=1",headers=h)
out=[]
for m,u,b in reqs:
    ts=[]
    for _ in range(3):
        t=time.time(); x=s.request(m,u,headers=h,data=b,timeout=60); ts.append(time.time()-t)
    out.append((statistics.median(ts),x.status_code,len(x.content),u.split("/rest/v1/")[-1][:110]))
out.sort(reverse=True)
for o in out[:30]: print(f"{o[0]:.3f} {o[1]} {o[2]:>8} {o[3]}")
print("total median sum",round(sum(o[0] for o in out),2),"n",len(out))
