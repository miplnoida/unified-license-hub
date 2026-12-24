import sys,uuid,datetime,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
STEPS={"Property Developer Licence Renewal":("d7ab123e-ceff-4b44-93a5-9278437b2183","2a8d2aaf-b296-498a-87bb-c4d4ca3eca41"),
       "Property Developer Licence Variation":("01bb85a1-fbfc-49e7-8f1c-260f7e99b897","6b6f221c-aee7-4c86-a77c-1b01bc758759")}
SVC="95fc322a-419a-4481-a65d-77725b78009c"; T="b8ad766d-3740-4b6e-a113-63f4c1b3b7d8"; V1="04f6f984-771a-423b-8f08-65c8b6d1688c"
WHY="Final approval switched on by default for post-licence requests (owner decision 2026-12-24)"
u=lambda: str(uuid.uuid4())
async def go(b):
    ctx,page=await login(b,"super_admin",quiet=True)
    async def call(m,p,body=None):
        st,t=await api(page,m,p,body); print(m,p[:90],st, "" if st<300 else t[:500])
        if st>=300: raise SystemExit(1)
        return json.loads(t) if t else None
    for n,(w,s) in STEPS.items():
        await call("POST","/rest/v1/rpc/approval_step_action_save",{"_payload":{"step_id":s,"action_type":"approve","label":"Approve","is_enabled":True,"require_comments":True,"sort_order":0,"next_step_mode":"end_workflow","end_state":"approved"}})
        if "Variation" in n: await call("PATCH",f"/rest/v1/approval_workflows?id=eq.{w}",{"description":"Licence variations for Property Developers: officer review, then supervisor decision."})
        await call("POST","/rest/v1/rpc/publish_workflow_version",{"_workflow_id":w,"_notes":WHY})
    await call("POST","/rest/v1/rpc/config_save",{"_table_name":"services","_payload":{"id":SVC,"description":"Request changes to the activities or conditions of an existing licence."},"_id":SVC,"_reason":WHY})
    await call("PATCH",f"/rest/v1/form_templates?id=eq.{T}",{"description":"Describe the requested variation and attach the supporting plan."})
    v=(await call("GET",f"/rest/v1/form_versions?id=eq.{V1}&select=*"))[0]; ff=await call("GET",f"/rest/v1/form_fields?version_id=eq.{V1}&select=*")
    print("fields in v1.0:",len(ff),v["status"])
    sc=copy.deepcopy(v["schema_snapshot"])
    for q in sc:
        q["id"]=u(); q["description"]="Describe the proposed change to your existing Property Developer licence."
        for r in q.get("rows",[]): r["id"]=u()
        ids={}
        for f in q["fields"]: ids[f["id"]]=f["id"]=u()
        for r in q.get("rows",[]):
            m={f["fieldName"]:f for f in q["fields"]}; r["fields"]=[m[x["fieldName"]] for x in r["fields"]]
    vid=u(); now=datetime.datetime.now(datetime.timezone.utc).isoformat()
    await call("PATCH",f"/rest/v1/form_versions?id=eq.{V1}",{"status":"archived"})
    await call("POST","/rest/v1/form_versions",{"id":vid,"template_id":T,"version":2,"schema_snapshot":sc,"status":"published","published_at":now,"change_notes":WHY,"semantic_version":"1.1","effective_from":now,"effective_until":None,"branched_from_version_id":V1})
    rows=[dict(id=f["id"],version_id=vid,section_id=q["id"],section_title=q["title"],section_order=q["sortOrder"],section_description=q["description"],section_is_repeatable=False,section_is_visible=True,field_type=f["type"],label=f["label"],field_name=f["fieldName"],required=f["required"],options=f.get("options"),validation=f.get("validation"),sort_order=i) for q in sc for i,f in enumerate(q["fields"])]
    await call("POST","/rest/v1/form_fields",rows); print("new version",vid)
asyncio.run(run(go))
