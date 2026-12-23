import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
async def main(b):
    for who in ["fit_proper_officer","super_admin"]:
        ctx,page=await login(b,who,quiet=True)
        print(who,"create committee:",await rpc(page,"fp_committee_create",{"_name":"Switch-off check committee","_quorum":3,"_approval_threshold_pct":50,"_description":"check","_regulator_id":None}))
        print(who,"create individual:",await rpc(page,"fp_individual_create",{"_payload":{"full_name":"Switch-off Check"}}))
        print(who,"set assessment status:",await rpc(page,"fp_assessment_set_status",{"_assessment_id":"00000000-0000-0000-0000-000000000001","_status":"closed","_note":"switch-off check"}))
        await ctx.close()
asyncio.run(run(main))
