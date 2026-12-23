import os,time,requests,statistics,sys
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
for acct in ["licensing_supervisor","prudential_supervisor","system_administrator"]:
    r=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":acct+"@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]},timeout=30); tok=r.json()["access_token"]
    h={"apikey":KEY,"Authorization":"Bearer "+tok,"Content-Type":"application/json","Prefer":"count=exact"}
    s=requests.Session(); s.get(SB+"/rest/v1/sectors?select=id&limit=1",headers=h)
    def t(m,p,b=None):
        ts=[]
        for _ in range(4):
            a=time.time(); x=s.request(m,SB+"/rest/v1/"+p,headers=h,json=b,timeout=60); ts.append(time.time()-a)
        return f"{statistics.median(ts):.3f} {x.status_code} {x.headers.get('content-range','')} {x.text[:90] if m=='POST' else ''}"
    print("==",acct)
    for tb in ["fp_individuals","fp_assessments","fp_findings","fp_conditions","sectors"]:
        print("  ",tb,t("GET",tb+"?select=id&limit=1"))
    for f,b in [("fp_dashboard_metrics",{}),("application_work_queue_counts",{}),("application_work_queue",{}),("supervisory_work_queue",{}),("supervisory_dashboard_operational_summary",{}),("sup_dashboard_summary",{}),("sec_get_user_context",{})]:
        print("  rpc",f,t("POST","rpc/"+f,b))
