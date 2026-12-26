from lib import *
from reg import mail,P
FORM={"r1":"Piton Commercial Bank Ltd","r2":"Soufriere Merchant Bank Ltd","r3":"Rodney Bay Developments Ltd","r4":"Laborie Savings Bank Ltd"}
async def one(b,k):
    name,_,sec,sub,cat=P[k]; ctx,page=await login(b,mail(k)); m=page.locator("main")
    ap=sql(f"select id from applications where applicant_id=(select id from auth.users where email='{mail(k)}') order by created_at desc limit 1")
    if ap and sql(f"select status from applications where id='{ap}'") not in ("rejected","approved"):
        await page.goto(BASE+f"/applications/{ap}/continue",wait_until="domcontentloaded"); await ready(page); await page.wait_for_timeout(1500); print(page.url.replace(BASE,"")); await ctl(page); 
        return await fill(page,k)
    await page.goto(BASE+"/applications/new",wait_until="domcontentloaded"); await ready(page)
    for l,o in (("#sector",sec),("#subsector",sub),("#category",cat)):
        cb=m.locator(l); await expect(cb).to_be_enabled(); await cb.click(); await page.get_by_role("option",name=o,exact=True).click()
    await m.get_by_role("button",name="Proceed to Forms").click(); await expect(m.get_by_text(re.compile("Step 2 of 5"))).to_be_visible(); await ready(page); await shot(page,f"T04-01-A-{k}")
    print(k,"forms offered:",[t for t in await m.get_by_role("heading").all_inner_texts()][:8]); print("URL",page.url.replace(BASE,"")); await fill(page,k)
async def fill(page,k):
    name,_,sec,sub,cat=P[k]; m=page.locator("main")
    await m.get_by_role("button",name=re.compile("^(Start|Continue|Edit|Resume)$")).first.click(); lab="Registered name of the "+("bank" if sec=="Banking" else "developer")
    await expect(m.get_by_text(lab).first).to_be_visible(); inp=m.get_by_text(lab).first.locator("xpath=following::input[1]")
    await m.get_by_role("button",name="Submit",exact=True).click(); await page.wait_for_timeout(1200); print("empty form refused:",[t for t in await m.locator(".text-destructive,[role=alert]").all_inner_texts() if len(t.strip())>2][:3])
    await inp.fill(name)
    async with page.expect_file_chooser() as fc: await m.get_by_role("button",name="Choose File").click()
    await (await fc.value).set_files("/tmp/ss/articles.pdf"); await expect(m.get_by_text(re.compile("articles",re.I)).first).to_be_visible(timeout=30000); await page.wait_for_timeout(1200)
    # save draft, reload and read back
    sd=m.get_by_role("button",name=re.compile("^Save( Draft)?$"))
    if await sd.count(): await sd.first.click(); await page.wait_for_timeout(1800); print("saved:",await toasts(page)); await page.reload(wait_until="domcontentloaded"); await ready(page); await page.wait_for_timeout(1500); f=m.get_by_text(lab).first; 
    if not await m.get_by_text(lab).count(): await m.get_by_role("button",name=re.compile("^(Start|Continue|Edit|Resume)$")).first.click()
    inp=m.get_by_text(lab).first.locator("xpath=following::input[1]"); await expect(inp).to_have_value(name); print("draft answer kept after reload"); await shot(page,f"T04-01-A-{k}-reopened")
    await m.get_by_role("button",name="Submit",exact=True).click(); await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000); print("form completed"); print(sql(f"select application_number,id,status,assigned_to from applications where applicant_id=(select id from auth.users where email='{mail(k)}')"))
async def main(b):
    for k in sys.argv[1:] or P: await one(b,k)
if __name__=="__main__": run(main)
