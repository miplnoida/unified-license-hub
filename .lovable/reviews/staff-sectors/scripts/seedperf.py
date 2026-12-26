"""2,000 temporary applications with their workflow records, for timing only."""
import uuid,datetime,random,sys
from api import *
random.seed(7)
tmpl=json.loads(sql("select to_jsonb(a) from applications a where application_number='APP-2026-000003'"))
secs=[(x.split("|")) for x in sql("select id,regulator_id from sectors where regulator_id is not null and id in (select sector_id from licensees)").splitlines()]
steps=[x.split("|") for x in sql("select s.workflow_id,s.id from approval_steps s join approval_workflows w on w.id=s.workflow_id").splitlines()]
admin="admin"; key=os.environ["SUPABASE_SERVICE_ROLE_KEY"]
def post(t,rows):
    rq=urllib.request.Request("http://127.0.0.1:8001/rest/v1/"+t,data=json.dumps(rows).encode(),headers={"apikey":key,"Authorization":"Bearer "+key,"Content-Type":"application/json","Prefer":"return=minimal"},method="POST")
    try: urllib.request.urlopen(rq).read()
    except urllib.error.HTTPError as e: print(t,e.code,e.read()[:400]); sys.exit(1)
now=datetime.datetime.utcnow()
apps=[];wis=[]
people=[r.split("|")[0] for r in sql("select distinct applicant_id from applications").splitlines()]
for i in range(2000):
    s,r=secs[i%len(secs)]; a=str(uuid.uuid4()); st=["submitted","in_progress","in_progress","under_review","rejected"][i%5]; ts=(now-datetime.timedelta(hours=i*3)).isoformat()+"Z"
    apps.append(dict(id=a,application_number=f"PERF-{i:05d}",applicant_id=people[i%len(people)],license_type="Timing licence",status=st,regulator_id=r,submitted_at=ts,data={"sector_id":s},request_kind="INITIAL",priority=[1,2,3,4][i%4]))
    if st in("in_progress","under_review"):
        w,sp=steps[i%len(steps)]; wis.append(dict(workflow_id=w,entity_type="application",entity_id=a,current_step_id=sp,status="active" if i%7 else "paused",started_at=ts))
for i in range(0,2000,250): post("applications",apps[i:i+250])
for i in range(0,len(wis),250): post("workflow_instances",wis[i:i+250])
print(sql("select count(*) from applications"),sql("select count(*) from workflow_instances"))
