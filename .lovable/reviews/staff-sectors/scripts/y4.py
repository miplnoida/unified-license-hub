from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1")
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main"); await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p)
    await m.get_by_role("tab",name="Screening",exact=True).click(); await p.wait_for_timeout(1200); await m.get_by_role("button",name=re.compile("^Run screening")).click(); await p.wait_for_timeout(5000); await snap(p,900); print(await toasts(p)); await p.reload(); await settle(p)
    print((await m.inner_text()).replace("\n"," | ")[:1500]); print(sql("select id,status,overall_status from fp_screening_runs") if 0 else sql("select left(to_jsonb(r)::text,600) from fp_screening_runs r"))
run(main)
