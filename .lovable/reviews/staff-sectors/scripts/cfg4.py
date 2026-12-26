from lib import *
async def openwf(page,name):
    m=page.locator("main"); await page.goto(BASE+"/workflows",wait_until="domcontentloaded"); hb=m.get_by_role("button",name=re.compile("^"+name)).first; await expect(hb).to_be_visible()
    if await hb.get_attribute("aria-expanded")!="true": await hb.click()
    await m.get_by_role("button",name="Edit Steps").click(); return m.get_by_role("region").first
async def main(b):
    ctx,page=await login(b,"admin"); d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog"))
    for name,plan in (("Banking Licence Approval",[(0,["Reject","Return for Correction","Request More Information"]),(1,["Reject","Send Back"])]),("Real Estate Licence Approval",[(0,["Reject","Return for Correction","Request More Information"]),(1,["Reject","Send Back"])])):
        reg=await openwf(page,name)
        for nth,acts in plan:
            for a in acts:
                bx=reg.locator("[data-testid^=step-actions-]").nth(nth)
                if await bx.get_by_text(a,exact=True).count(): continue
                await bx.get_by_role("button",name="Add Action").click(); await bx.get_by_role("combobox",name="Action Type").first.click(); await page.get_by_role("option",name=a,exact=True).click()
                await bx.get_by_role("button",name="Save Action").click(); await expect(bx.get_by_role("button",name="Save Action")).to_have_count(0)
        await reg.get_by_role("button",name=re.compile("^Done")).first.click(); await reg.get_by_role("button",name="Publish New Version").click(); await d.get_by_role("button",name="Publish",exact=True).click(); await expect(d).to_have_count(0); await page.wait_for_timeout(800)
        print(name,[t.strip() for t in await reg.get_by_text(re.compile("Current: v")).all_inner_texts()]); await shot(page,"T01-05-v2-"+name.split()[0])
    print(sql("select w.name,s.step_order,string_agg(a.label,', ' order by a.sort_order) from approval_workflows w join approval_steps s on s.workflow_id=w.id join approval_step_actions a on a.step_id=s.id where w.name in ('QA-E1 Workflow','Banking Licence Approval','Real Estate Licence Approval') group by 1,2 order by 1,2"))
if __name__=="__main__": run(main)
