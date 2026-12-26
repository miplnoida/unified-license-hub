from api import *
from reg import mail
import uuid
A={n:sql(f"select id from applications where application_number='APP-2026-00000{n}'") for n in range(1,6)}
R="7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece"; BANK="00000000-0000-4000-8000-000000000201"
r1,r4,r2=mail("r1"),mail("r4"),mail("r2")
state=lambda: sql("select (select md5(string_agg(a::text,'' order by id)) from applications a),(select count(*) from licenses),(select md5(string_agg(s::text,'' order by id)) from sectors s),(select md5(string_agg(s::text,'' order by id)) from approval_steps s),(select md5(string_agg(s::text,'' order by id)) from fee_configurations s),(select md5(string_agg(status,'' order by id)) from registrations)")
S0=state()
def t(case,label,who,m,path,body=None,ok=()):
    s,b=rest(who,m,path,body); msg=(b.get("code") or b.get("message") or b.get("error") or json.dumps(b)) if isinstance(b,dict) else json.dumps(b); print(f"{case:9} {label:62} {str(who):30} {s} {str(msg)[:110]}",flush=True)
def r(case,label,who,fn,args): t(case,label,who,"POST","/rest/v1/rpc/"+fn,args)
q=sql("select data::text from applications where id='%s'"%A[4]); d4=json.loads(q)
cls=dict(sector_id=d4["sector_id"],sub_sector_id=d4["sub_sector_id"],category_id=d4["category_id"])
# 01 taxonomy
for w in ("app","A","ro",r1,None):
    t("T01-01-B","rename a sector directly",w,"PATCH",f"/rest/v1/sectors?id=eq.{BANK}",{"name":"X"}); t("T01-01-B","add a sector directly",w,"POST","/rest/v1/sectors",{"name":"Unauthorised sector","status":"active"})
sid=sql("select s.id from approval_steps s join approval_workflows w on w.id=s.workflow_id where w.name='Banking Licence Approval' order by step_order limit 1")
for w in ("ro",r1,"fin",None): t("T01-05-B","change a workflow step directly",w,"PATCH",f"/rest/v1/approval_steps?id=eq.{sid}",{"name":"X"})
# 03 registration
reg=sql("select id from registrations where registration_reference='REG-2026-000004'"); st=sql("select step_id||' '||id from (select current_step_id step_id,id from workflow_instances where entity_id='%s' order by created_at desc limit 1) x"%reg).split()
for w in ("ro",r1,"B","admin",None): t("T03-01-B","act on an approved registration",w,"POST","/functions/v1/perform-registration-workflow-action",{"registration_id":reg,"instance_id":st[-1],"step_id":st[0],"action_type":"approve","comments":"check"})
t("T03-01-B","read another person's registration",r1,"GET",f"/rest/v1/registrations?id=eq.{reg}&select=id")
ent=sql("select id from licensees where name='Piton Commercial Bank Ltd'")
for w in ("m-institution-b",r4,"B","other",None): t("T03-06-B","open the institution record directly",w,"GET",f"/rest/v1/licensees?id=eq.{ent}&select=id,name")
# 04 draft and submission
r("T04-01-B","second unfinished application in the same category",r2,"create_application_draft",{"_license_type":"Commercial Bank Licence","_data":cls,"_regulator_id":R})
r("T04-01-B","unknown category",r1,"create_application_draft",{"_license_type":"X","_data":{**cls,"category_id":str(uuid.uuid4())},"_regulator_id":R})
r("T04-01-B","no classification",r1,"create_application_draft",{"_license_type":"X","_data":{},"_regulator_id":R})
r("T04-01-B","signed out",None,"create_application_draft",{"_license_type":"X","_data":cls,"_regulator_id":R})
t("T04-01-B","read another applicant's application",r1,"GET",f"/rest/v1/applications?id=eq.{A[2]}&select=id")
for w,l in ((r2,"edit after submission"),(r1,"edit another applicant's application")): r("T04-02-B",l,w,"application_draft_save",{"_application_id":A[2],"_data":{"x":1}})
r("T04-02-B","submit twice",r2,"submit_application",{"_application_id":A[2],"_ack_text":"x"}); r("T04-02-B","submit another applicant's",r1,"submit_application",{"_application_id":A[2],"_ack_text":"x"})
t("T04-02-B","set own status directly",r2,"PATCH",f"/rest/v1/applications?id=eq.{A[2]}",{"status":"approved"})
# 04-03 information requests
item=[{"prompt":"Explain","required":True}]
r("T04-03-B","request with a past due date","A","application_rfi_raise",{"_payload":{"application_id":A[2],"summary":"x","due_at":"2026-01-01T00:00:00Z","items":item}})
r("T04-03-B","request on an approved application","A","application_rfi_raise",{"_payload":{"application_id":A[4],"summary":"x","items":item}})
r("T04-03-B","request without a question","A","application_rfi_raise",{"_payload":{"application_id":A[2],"summary":"x","items":[]}})
for w in ("ro","B","other",r2,None): r("T04-03-B","request by an unauthorised person",w,"application_rfi_raise",{"_payload":{"application_id":A[2],"summary":"x","items":item}})
# 04-05 issued licence
for w in ("A","ro","other",r1,None): r("T04-05-B","final approval called directly",w,"perform_final_workflow_approval",{"_application_id":A[2],"_instance_id":None,"_step_id":None,"_comments":"x","_actor_id":None})
lic=sql("select id from licenses where application_id='%s'"%A[4])
for w in ("A",r1,"ro",None): t("T04-05-B","change an issued licence directly",w,"PATCH",f"/rest/v1/licenses?id=eq.{lic}",{"status":"revoked"})
# 08
fc=sql("select id from fee_configurations limit 1"); led=sql("select id from fee_ledger_entries limit 1")
for w in ("fin",r1,"A",None): t("T08-01-B","change a fee setting directly",w,"PATCH",f"/rest/v1/fee_configurations?id=eq.{fc}",{"amount":1}); t("T08-01-B","change a recorded ledger entry",w,"PATCH",f"/rest/v1/fee_ledger_entries?id=eq.{led}",{"amount":1})
p5=sql("select id from payments where application_id='%s'"%A[5]); p2=sql("select id from payments where application_id='%s'"%A[2])
for w in ("other","A",r2,None): r("T08-01-B","verify a payment without authority",w,"payment_finance_decide",{"_payment_id":p2,"_decision":"verify"})
r("T08-01-B","verify twice (kept once)","fin","payment_finance_decide",{"_payment_id":p5,"_decision":"verify"}); r("T08-01-B","unknown decision","fin","payment_finance_decide",{"_payment_id":p2,"_decision":"x"})
print("NOTHING CHANGED:",S0==state()); a,b=S0.split("|"),state().split("|"); print([x==y for x,y in zip(a,b)])
