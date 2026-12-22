from ex import *
async def dump(page,n=2500):
    m=page.locator("main"); print((await m.inner_text()).replace("\n"," | ")[:n]); print("   buttons:",[x for x in await m.get_by_role("button").all_inner_texts() if x.strip()]); print("   tabs:",await m.get_by_role("tab").all_inner_texts())
async def main(b):
    cur=None
    try:
        _,ps1=await login(b,"ps1"); cur=ps1
        if "create" in sys.argv:
            await ps1.goto(BASE+"/supervision/thematic-reviews/new",wait_until="domcontentloaded")
            m=ps1.locator("main"); await expect(m.get_by_text("New Thematic Review")).to_be_visible()
            nxt=m.get_by_role("button",name="Next"); print("NEG empty title: Next disabled =",await nxt.is_disabled())
            await m.get_by_placeholder("e.g. Mis-selling").fill("Loan classification and provisioning practices 2026 - cohort review")
            await m.get_by_placeholder("What are you trying to test?").fill("Banks rated Fair or weaker classify past-due loans later than the prudential standard requires.")
            await m.locator("textarea").nth(1).fill("Cohort: three commercial banks. Questionnaire of six questions on classification policy; sample of 25 past-due loans per bank; results compared across the cohort.")
            await nxt.click()
            print("NEG no institution: Next disabled =",await nxt.is_disabled())
            for n in ["Windward","Coral Harbour","Meridian"]:
                await m.get_by_placeholder("Search licensees").fill(n); await m.locator("button",has_text=n).first.click()
            print("selected:",await m.locator(".cursor-pointer").all_inner_texts())
            await nxt.click()
            d=m.locator("input[type=date]"); await d.nth(0).fill("2027-01-04"); await d.nth(1).fill("2027-03-31")
            await nxt.click(); print("review step:",(await m.inner_text()).replace("\n"," | ")[-420:])
            await m.get_by_role("button",name="Create Review").click(); await tst(ps1,"created")
            await expect(ps1).to_have_url(re.compile(r"thematic-reviews/[0-9a-f-]{36}")); open("thematic_url.txt","w").write(ps1.url.replace(BASE,""))
        U=open("thematic_url.txt").read().strip()
        await ps1.goto(BASE+U,wait_until="domcontentloaded"); await expect(ps1.locator("main")).to_contain_text("Loan classification"); await dump(ps1)
    except Exception:
        await fail(cur,"t1203"); raise
if __name__=="__main__": asyncio.run(run(main))
