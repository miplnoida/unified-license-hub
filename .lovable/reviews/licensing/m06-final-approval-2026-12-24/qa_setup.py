import sys,uuid,datetime
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
REG="7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece"; SEC="44a3fe78-346a-4252-885b-cd6fac61f59d"; SUB="385f7e12-318b-42a6-ae90-68801ea59069"; CAT="4d8f044c-2eab-48d1-8cbf-0602747f4aa3"
OFF="745d7e65-6d87-4014-9b7f-0cc9d07d0054"; SUP="324cd2a4-97f9-414f-8e13-afa890e48d87"
SVC="QA-B1 Licence Variation"; WHY="T06-02 on-screen check of default final approval (owner request 2026-12-24)"
OUT=Path(__file__).parent/"qa.json"; made={}
u=lambda: str(uuid.uuid4())
def F(t,l,n): return dict(id=u(),type=t,label=l,fieldName=n,required=True,placeholder="")
async def go(b):
    ctx,page=await login(b,"super_admin",quiet=True)
    async def call(m,p,body=None):
        st,t=await api(page,m,p,body); print(m,p[:70],st,"" if st<300 else t[:500]); OUT.write_text(json.dumps(made,indent=1))
        if st>=300: raise SystemExit(1)
        return json.loads(t) if t else None
    R=lambda n,a: call("POST","/rest/v1/rpc/"+n,a)
    s=await R("config_save",{"_table_name":"services","_payload":{"name":SVC,"sector_id":SEC,"sub_sector_id":SUB,"status":"active","lifecycle_stage":"post_license","regulator_id":REG},"_reason":WHY}); made["service"]=s["id"]
    w=await R("create_approval_workflow_with_steps",{"_workflow":{"name":"QA-B1 Licence Variation Approval","description":"Licence variations: officer review, then supervisor decision.","license_type":"general","entity_type":"post_application","regulator_id":REG,"sector_id":SEC,"sub_sector_id":SUB,"category_id":CAT,"service_id":s["id"],"is_active":True},"_steps":[
      {"step_order":1,"name":"Officer Review","approver_role":"licensing_officer","approver_role_id":OFF,"approver_type":"role_based_user","approver_config":{"role_ids":[OFF]},"sla_hours":48,"allowed_actions":["approve","reject"]},
      {"step_order":2,"name":"Supervisor Decision","approver_role":"analyst","approver_role_id":SUP,"approver_type":"role_based_user","approver_config":{"role_ids":[SUP]},"sla_hours":72,"allowed_actions":["approve","reject"]}]}); made["workflow"]=w["workflow_id"]
    st=await call("GET",f"/rest/v1/approval_steps?workflow_id=eq.{w['workflow_id']}&select=id,step_order&order=step_order")
    for i,x in enumerate(st):
        for j,(t,l) in enumerate([("approve","Approve"),("reject","Reject")]):
            end=("rejected" if t=="reject" else ("approved" if i==1 else None))
            await R("approval_step_action_save",{"_payload":{"step_id":x["id"],"action_type":t,"label":l,"is_enabled":True,"require_comments":True,"sort_order":j,"next_step_mode":"end_workflow" if end else "next","end_state":end}})
    await R("publish_workflow_version",{"_workflow_id":w["workflow_id"],"_notes":"First version"})
    tid,vid=u(),u(); now=datetime.datetime.now(datetime.timezone.utc).isoformat()
    fs=[F("textarea","Current activity or licence condition","current_scope"),F("textarea","Proposed activity or licence condition","proposed_scope"),F("textarea","Reason for the variation","variation_reason")]
    sc=[dict(id=u(),title="Requested licence variation",description="Describe the proposed change to the licence.",isRepeatable=False,sortOrder=0,fields=fs,rows=[dict(id=u(),columns=1,fields=[f]) for f in fs])]
    await call("POST","/rest/v1/form_templates",{"id":tid,"name":"QA-B1 Licence Variation Form","description":"Describe the requested variation.","form_type":"post_license","sector":"QA-B1 Sector","service":SVC,"sector_id":SEC,"sub_sector_id":SUB,"category_id":CAT,"service_id":s["id"],"regulator_id":REG,"is_reusable":True,"status":"published","form_order":0}); made["form"]=tid
    await call("POST","/rest/v1/form_versions",{"id":vid,"template_id":tid,"version":1,"schema_snapshot":sc,"status":"published","published_at":now,"change_notes":"Initial publish","semantic_version":"1.0","effective_from":now,"effective_until":None}); made["version"]=vid
    OUT.write_text(json.dumps(made,indent=1)); print(made)
asyncio.run(run(go))
