from lib import *
C=open('r_src.txt').read().strip()
async def confirm_any(page,text):
    d=page.get_by_role("dialog")
    try: await expect(d).to_be_visible(timeout=3000)
    except AssertionError: return
    print("DIALOG:",(await d.inner_text()).replace("\n"," | ")[:300])
    tb=d.get_by_role("textbox")
    if await tb.count(): await tb.first.fill(text)
    await d.get_by_role("button").filter(has_not_text=re.compile("Cancel|Close")).last.click()
    await expect(d).to_be_hidden(timeout=20000)
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-policy-components/"+C,wait_until="domcontentloaded")
        m=page.locator("main"); await m.get_by_role("button",name="Add source binding").click()
        await m.get_by_role("combobox",name="Supervisory fact 1").click()
        await page.get_by_role("listbox").get_by_role("option",name=re.compile("CROSS_BORDER_TRANSFER_SHARE")).click()
        await m.get_by_role("combobox",name="Kind of source 1").click(); await page.get_by_role("listbox").get_by_role("option",name="Return",exact=True).click()
        await m.get_by_role("textbox",name="Source reference 1").fill("Quarterly AML/CFT return, schedule 3 (transfers)")
        await m.get_by_role("button",name="Save draft").click()
        await expect(m.get_by_text("Outstanding before this version can be submitted")).to_have_count(0,timeout=20000)
        await m.get_by_role("textbox",name="Applies from").fill("2026-12-22"); await m.get_by_role("button",name="Save dates").click()
        await expect(m.get_by_role("button",name="Save dates")).to_be_disabled(timeout=20000)
        await m.get_by_role("button",name="Submit for approval").click(); await confirm_any(page,"Source binding for the cross-border transfer share fact is ready for independent approval.")
        await expect(m.get_by_role("button",name="Submit for approval")).to_have_count(0,timeout=20000)
        x=await m.aria_snapshot(); i=x.find("heading"); print("MAKER VIEW:",x[i:i+500].replace("\n"," "))
    except Exception: await fail(page,"u3a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-policy-components/"+C,wait_until="domcontentloaded")
        m=page.locator("main"); await expect(m.get_by_role("heading",level=1)).to_be_visible()
        for step in range(2):
            names=[n for n in await m.get_by_role("button").all_inner_texts() if n.strip()]; print("HEAD BUTTONS:",names[:12])
            b2=m.get_by_role("button",name=re.compile(r"^(Approve|Activate|Publish)"))
            if not await b2.count(): break
            lab=await b2.first.inner_text(); await b2.first.click(); await confirm_any(page,"Reviewed independently of the author: the binding names the return that supplies the fact.")
            await expect(m.get_by_role("button",name=lab,exact=True)).to_have_count(0,timeout=20000); print("did",lab)
        x=await m.aria_snapshot(); i=x.find("heading"); print("HEAD VIEW:",x[i:i+400].replace("\n"," "))
    except Exception: await fail(page,"u3b"); raise
asyncio.run(run(main))
