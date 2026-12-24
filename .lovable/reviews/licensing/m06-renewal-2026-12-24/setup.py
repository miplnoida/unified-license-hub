import sys,re,uuid,datetime
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
REG="074dbd46-12dd-43da-9076-8a335d88b9cf"; SEC="7cdfbbba-ee15-4da1-a88a-41845255dcc2"; SUB="c1595a5b-83ab-4342-b844-ba505732f8d5"; CAT="0446439e-daae-4034-99ea-4b4a89acdece"
OFF="745d7e65-6d87-4014-9b7f-0cc9d07d0054"; SUP="324cd2a4-97f9-414f-8e13-afa890e48d87"
SVC="Property Developer Licence Renewal"; FORM="Property Developer Licence Renewal Form"; REASON="Owner request 2026-12-24: renewal service for Real Estate, Property Developers"
OUT=Path(__file__).parent/"created.json"
u=lambda: str(uuid.uuid4())
docv={"maxSizeMB":20,"allowedTypes":[".pdf",".jpg",".jpeg",".png"]}
def F(t,l,n,req=True,**k): return dict(id=u(),type=t,label=l,fieldName=n,required=req,placeholder="",**k)
def S(i,title,desc,fs): return dict(id=u(),title=title,description=desc,isRepeatable=False,sortOrder=i,fields=fs,rows=[dict(id=u(),columns=1,fields=[f]) for f in fs])
def schema(): return [
 S(0,"Changes since the last licence term","Report anything that has changed since the licence was issued or last renewed.",[
  F("radio","Has the ownership, a director or a key person changed since the last licence term?","ownership_or_management_changed",options=["Yes","No"]),
  F("textarea","Details of changes since the last licence term (enter None if there are none)","changes_since_last_term")]),
 S(1,"Current development activity","Summarise the projects carried on under this licence.",[
  F("number","Number of active residential projects","active_residential_projects",validation={"min":0}),
  F("number","Number of residential units under construction","units_under_construction",validation={"min":0}),
  F("textarea","Statement supporting renewal","renewal_statement")]),
 S(2,"Supporting documents","PDF, JPG or PNG, up to 20 MB each.",[
  F("file","Certificate of Good Standing","doc_good_standing",validation=docv),
  F("file","Latest annual financial statements","doc_financial_statements",validation=docv)])]
async def go(b):
    if OUT.exists(): raise SystemExit("already run")
    ctx,page=await login(b,"super_admin",quiet=True); made={}
    def save(): OUT.write_text(json.dumps(made,indent=1))
    async def call(m,p,body=None):
        st,t=await api(page,m,p,body)
        if st>=300: print("ERR",p,st,t[:600]); save(); raise SystemExit(1)
        return json.loads(t) if t else None
    async def R(n,a): return await call("POST","/rest/v1/rpc/"+n,a)
    ex=await call("GET",f"/rest/v1/services?sub_sector_id=eq.{SUB}&select=id,name"); assert ex==[],ex
    s=await R("config_save",{"_table_name":"services","_payload":{"name":SVC,"sector_id":SEC,"sub_sector_id":SUB,"status":"active","lifecycle_stage":"renewal","regulator_id":REG},"_reason":REASON}); made["service"]=s["id"]; save()
    f=await R("config_save",{"_table_name":"fee_configurations","_payload":{"name":"Property Developer Licence Renewal Fee","fee_type":"Renewal Fee","amount":100,"min_amount":0,"currency":"XCD","calculation_type":"fixed","is_active":True,"sector_id":SEC,"sub_sector_id":SUB,"service_id":s["id"],"regulator_id":REG,"group_id":u()},"_reason":REASON}); made["fee"]=f["id"]; save()
    g=await R("config_save",{"_table_name":"license_fee_bindings","_payload":{"binding_key":"RE_PROPERTY_DEVELOPER_RENEWAL_FEE","description":"Property Developer licence renewal fee","fee_configuration_id":f["id"],"fee_type_code":"RENEWAL_FEE","matter_kind":"renewal","currency":"XCD","regulator_id":REG,"sector_id":SEC,"sub_sector_id":SUB,"category_id":CAT,"purpose":"PRODUCTION","trigger_event":"Renewal Submission","trigger_timing":"ON_ENTER","workflow_step_key":"renewal_submission","gate_policy":"BLOCK_UNTIL_VERIFIED","charge_basis":"FLAT","quantity":1,"due_days":30,"blocking":True,"payment_verification_required":True,"is_active":True,"effective_from":datetime.date.today().isoformat()},"_reason":REASON}); made["binding"]=g["id"]; save()
    w=await R("create_approval_workflow_with_steps",{"_workflow":{"name":"Property Developer Licence Renewal Approval","description":"Licence renewals for Property Developers: officer review, then supervisor decision.","license_type":"general","entity_type":"post_application","regulator_id":REG,"sector_id":SEC,"sub_sector_id":SUB,"category_id":CAT,"service_id":s["id"],"is_active":True},"_steps":[
      {"step_order":1,"name":"Officer Review","approver_role":"licensing_officer","approver_role_id":OFF,"approver_type":"role_based_user","approver_config":{"role_ids":[OFF]},"sla_hours":48,"allowed_actions":["approve","reject"]},
      {"step_order":2,"name":"Supervisor Decision","approver_role":"analyst","approver_role_id":SUP,"approver_type":"role_based_user","approver_config":{"role_ids":[SUP]},"sla_hours":72,"allowed_actions":["approve","reject"]}]}); made["workflow"]=w["workflow_id"]; save()
    st=await call("GET",f"/rest/v1/approval_steps?workflow_id=eq.{w['workflow_id']}&select=id,step_order&order=step_order")
    for i,x in enumerate(st):
        for j,(t,l) in enumerate([("approve","Approve"),("reject","Reject")]):
            end=("rejected" if t=="reject" else ("approved" if i==1 else None))
            await R("approval_step_action_save",{"_payload":{"step_id":x["id"],"action_type":t,"label":l,"is_enabled":True,"require_comments":True,"sort_order":j,"next_step_mode":"end_workflow" if end else "next","end_state":end}})
    made["steps"]=[x["id"] for x in st]; save()
    p=await R("publish_workflow_version",{"_workflow_id":w["workflow_id"],"_notes":"First version"}); made["workflow_version"]=(p[0] if isinstance(p,list) else p)["id"]; save()
    tid,vid=u(),u(); sc=schema(); now=datetime.datetime.now(datetime.timezone.utc).isoformat()
    await call("POST","/rest/v1/form_templates",{"id":tid,"name":FORM,"description":"Annual renewal of a Property Developer licence.","form_type":"post_license","sector":"Real Estate","sub_sector":"Property Developers","category":"Residential","service":SVC,"sector_id":SEC,"sub_sector_id":SUB,"category_id":CAT,"service_id":s["id"],"regulator_id":REG,"is_reusable":True,"status":"published","form_order":0}); made["form"]=tid; save()
    await call("POST","/rest/v1/form_versions",{"id":vid,"template_id":tid,"version":1,"schema_snapshot":sc,"status":"published","published_at":now,"change_notes":"Initial publish","semantic_version":"1.0","effective_from":now,"effective_until":None}); made["form_version"]=vid; save()
    rows=[dict(id=f["id"],version_id=vid,section_id=q["id"],section_title=q["title"],section_order=q["sortOrder"],section_description=q["description"],section_is_repeatable=False,section_is_visible=True,field_type=f["type"],label=f["label"],field_name=f["fieldName"],required=f["required"],options=f.get("options"),validation=f.get("validation"),sort_order=i) for q in sc for i,f in enumerate(q["fields"])]
    await call("POST","/rest/v1/form_fields",rows); save(); print(json.dumps(made,indent=1))
asyncio.run(run(go))
