import requests,os,time,json
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
names=json.loads(os.popen("""lovable supabase query "select split_part(email,'@',1) e from profiles where email like '%@mishainfotech.com' and user_type='employee' order by 1" """).read())
fails=0; seen=0
for row in names:
    a=row["e"]
    r=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":a+"@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]},timeout=30)
    if r.status_code!=200: continue
    h={"apikey":KEY,"Authorization":"Bearer "+r.json()["access_token"],"Content-Type":"application/json"}
    g=lambda q: requests.get(SB+"/rest/v1/"+q,headers=h,timeout=60).json()
    ind=g("fp_individuals?select=id"); ass=g("fp_assessments?select=assessment_type,status"); fin=g("fp_findings?select=severity,resolution_status"); con=g("fp_conditions?select=status")
    types={}
    for x in ass: types[x["assessment_type"] or "unknown"]=types.get(x["assessment_type"] or "unknown",0)+1
    exp={"individuals":len(ind),"activeAssessments":sum(1 for x in ass if x["status"] is not None and x["status"] not in("closed","determined")),"assessmentTotal":len(ass),
         "openFindings":sum(1 for x in fin if x["resolution_status"]=="open"),"openHighSeverityFindings":sum(1 for x in fin if x["severity"]=="high" and x["resolution_status"] is not None and x["resolution_status"] not in("confirmed","false_positive")),
         "activeConditions":sum(1 for x in con if x["status"] in("open","overdue"))}
    t=time.time(); rr=requests.post(SB+"/rest/v1/rpc/fp_dashboard_metrics",headers=h,json={},timeout=60); dt=time.time()-t
    got=rr.json(); gt={x["type"]:x["count"] for x in got.get("assessmentTypes",[])} if rr.status_code==200 else None
    ok=rr.status_code==200 and all(got[k]==v for k,v in exp.items()) and gt==types
    seen+= exp["individuals"]>0; fails+= not ok
    print("OK " if ok else "FAIL",a,exp,round(dt,2), "" if ok else rr.text[:200])
r=requests.post(SB+"/rest/v1/rpc/fp_dashboard_metrics",headers={"apikey":KEY,"Content-Type":"application/json"},json={}); print("signed-out:",r.status_code)
print("roles with Fit & Proper rows:",seen,"failures:",fails)
