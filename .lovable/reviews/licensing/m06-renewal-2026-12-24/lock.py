import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
M=json.loads((Path(__file__).parent/"created.json").read_text())
async def go(b):
    ctx,page=await login(b,"super_admin",quiet=True)
    r=await rpc(page,"approval_step_action_save",{"_payload":{"step_id":M["steps"][1],"action_type":"approve","label":"Approve","is_enabled":False,"require_comments":True,"sort_order":0,"next_step_mode":"end_workflow","end_state":"approved"}}); print(r[0])
    r=await rpc(page,"publish_workflow_version",{"_workflow_id":M["workflow"],"_notes":"Final approval switched off at Supervisor Decision: submission and review only (owner decision 2026-12-24)"}); print(r[0])
    for i,s in enumerate(M["steps"]): print(i+1,json.loads((await rpc(page,"user_can_act_on_workflow_step",{"_user_id":(await page.evaluate("JSON.parse(localStorage.getItem(Object.keys(localStorage).find(x=>x.endsWith('-auth-token')))).user.id")),"_step_id":s}))[1]).get("allowed_actions"))
asyncio.run(run(go))
