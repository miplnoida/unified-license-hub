from lib import *
for k in("maker","approver","approver-other"): E["pol-"+k]=f"qa-m01-policy-{k}@qa.olras.invalid"
E["pol-ro"]="qa-m01-read-only@qa.olras.invalid"
async def main(b):
    c,p=await login(b,"pol-maker"); await p.goto(BASE+"/admin/supervisory-policy-components"); await ready(p); await ctl(p)
    await p.get_by_role("button",name=re.compile("New|Create|Add")).first.click(); await snap(p,3500)
run(main)
