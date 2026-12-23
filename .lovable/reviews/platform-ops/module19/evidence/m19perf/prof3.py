import json,os,time,requests
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
reqs=[r for r in json.load(open('reqs.json')) if 'audit' in r[1] or 'profile_names' in r[1]]
tok=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":"licensing_supervisor@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]}).json()["access_token"]
h={"apikey":KEY,"Authorization":"Bearer "+tok,"Content-Type":"application/json","Prefer":"count=exact"}
for m,u,b in reqs:
    t=time.time(); r=requests.request(m,u,headers=h,data=b,timeout=60); print(round(time.time()-t,2),r.status_code,len(r.content),m,u.split("/rest/v1/")[-1][:230],(b or "")[:120])
