import os,time,requests
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
for a in ["prudential_analyst","licensing_supervisor"]:
    tok=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":a+"@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]}).json()["access_token"]
    h={"apikey":KEY,"Authorization":"Bearer "+tok,"Prefer":"count=exact","Range":"0-0"}
    print(a)
    for t in ["return_filings?select=id","v_prudential_current_breaches?select=entity_id","supervisory_plan_actions?select=id","reporting_periods?select=id","complaints?select=id","conduct_alerts?select=id","applications?select=id","decision_artifacts?select=id","return_filings?select=id,reporting_periods(due_date)"]:
        s=time.time(); r=requests.get(SB+"/rest/v1/"+t,headers=h,timeout=60); print("  ",round(time.time()-s,2),r.status_code,r.headers.get("content-range"),t, r.text[:90] if r.status_code>=400 else "")
