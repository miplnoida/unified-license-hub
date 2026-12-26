from cfg4 import *
async def main(b):
    ctx,page=await login(b,"admin"); d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog"))
    for w in ("Banking Licence Approval","Real Estate Licence Approval"):
        reg=await openwf(page,w)
        for nth,a in ((0,"Return for Correction"),(0,"Request More Information"),(1,"Send Back")):
            bx=reg.locator("[data-testid^=step-actions-]").nth(nth); card=bx.locator("div.p-3").filter(has_text=a).first
            await card.locator("button.text-destructive").click(); await page.locator(".swal2-confirm").click(); await expect(bx.get_by_text(a,exact=True)).to_have_count(0); await page.wait_for_timeout(500)
            await bx.get_by_role("button",name="Add Action").click(); at=bx.get_by_role("combobox",name="Action Type").first; nx=bx.get_by_role("combobox",name="What happens next?").first
            await at.click(); 
            if await page.get_by_role("option",name="Reject",exact=True).count(): await page.get_by_role("option",name="Reject",exact=True).click(); await page.wait_for_timeout(400); print("as Reject:",await nx.inner_text()); await at.click()
            await page.get_by_role("option",name=a,exact=True).click(); await page.wait_for_timeout(300); print(a,"outcome:",await nx.inner_text())
            await bx.get_by_role("button",name="Save Action").click(); await expect(bx.get_by_role("button",name="Save Action")).to_have_count(0)
        await shot(page,"T01-05-A-"+w.split()[0]); await reg.get_by_role("button",name=re.compile("^Done")).first.click(); await reg.get_by_role("button",name="Publish New Version").click(); await d.get_by_role("button",name="Publish",exact=True).click(); await expect(d).to_have_count(0); await page.wait_for_timeout(800); print(w,await reg.get_by_text(re.compile("Current: v")).all_inner_texts())
run(main)
