from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        if "finding" in sys.argv:
            p=await show(ex1,E,"Workpapers",100)
            await p.get_by_role("button",name="Raise finding").first.click()
            d=ex1.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.locator("#fnd_title").fill("Non-performing loans classified better than arrears status supports")
            await d.locator("#fnd_cat").fill("ASSET_CLASSIFICATION")
            await d.locator("#fnd_conf").click(); await ex1.get_by_role("option",name=re.compile("^Confidential")).click()
            await d.locator("#fnd_obs").fill("Four of 25 sampled loans over 90 days past due were classified one grade better than required; provisions are understated.")
            await d.locator("#fnd_crit").fill("Prudential Standard on Asset Classification and Provisioning, paragraph 12")
            await d.locator("#fnd_due").fill("2027-03-31")
            await d.locator("#fnd_action").fill("Reclassify the affected loans, raise the additional provisions and re-perform classification for the full past-due portfolio.")
            await d.get_by_role("button",name=re.compile("Raise|Create")).last.click()
            await expect(ex1).to_have_url(re.compile("/supervision/findings/")); print("finding url:",ex1.url); open("finding_c.txt","w").write(ex1.url.replace(BASE,""))
            await expect(ex1.locator("main")).to_contain_text("Non-performing loans"); print("author sees finding page:",(await ex1.locator("main").inner_text()).replace("\n"," | ")[:900])
            print("   buttons:",[x for x in await ex1.locator("main").get_by_role("button").all_inner_texts() if x.strip()])
        F=open("finding_c.txt").read().strip(); fid=F.split("/")[-1]
        if "conf" in sys.argv:
            p=await show(ex1,E,"Findings",700)
            for k in ["ex2","is1","pa1","oos","inst2"]:
                _,pg=await login(b,k)
                print(k,"reads confidential finding via API:",(await api(pg,"GET",f"/rest/v1/supervisory_finding?select=reference,confidentiality,status&id=eq.{fid}"))[1][:120])
                await pg.context.close()
        if "exitneg" in sys.argv:
            p=await show(ex1,E,"Current step",100)
            await p.get_by_role("button",name="Record exit meeting").click(); await tst(ex1)
            p=await show(ex1,E,"Current step",1500)
    except Exception:
        await fail(cur,"t13d"); raise
asyncio.run(run(main))
