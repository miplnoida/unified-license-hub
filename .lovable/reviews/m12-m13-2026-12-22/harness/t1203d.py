from ex import *
from t1203b import U,rid
async def main(b):
    for k in ["pa1","oos","ro","inst2","ex1"]:
        _,pg=await login(b,k)
        await pg.goto(BASE+U,wait_until="domcontentloaded")
        await expect(pg.locator("body")).to_contain_text(re.compile("Access Denied|TR-2026-0002|not found|404|Dashboard",re.I))
        body=(await pg.locator("main").inner_text() if await pg.locator("main").count() else await pg.locator("body").inner_text()).replace("\n"," | ")[:140]
        print(k,"page:",pg.url.replace(BASE,"")[:50],"|",body)
        print("  reads:",(await api(pg,"GET",f"/rest/v1/thematic_reviews?select=code&id=eq.{rid}"))[1][:60],"| findings:",(await api(pg,"GET",f"/rest/v1/thematic_review_findings?select=id&review_id=eq.{rid}"))[1][:40])
        print("  create:",(await api(pg,"POST","/rest/v1/rpc/thematic_review_create",{"_payload":{"title":"Review attempted without authority"}}))[1][:110])
        print("  finding:",(await api(pg,"POST","/rest/v1/rpc/thematic_review_finding_save",{"_payload":{"review_id":rid,"title":"Finding attempted without authority","severity":"low"}}))[1][:110])
    _,ps2=await login(b,"ps2")
    await ps2.goto(BASE+"/supervision/thematic-reviews",wait_until="domcontentloaded"); await expect(ps2.locator("main")).to_contain_text("TR-2026-0002")
    print("ps2 list:",(await ps2.locator("tr",has_text="TR-2026-0002").first.inner_text()).replace("\n"," | ").replace("\t"," | ")[:300])
    print("closed review: add finding:",(await api(ps2,"POST","/rest/v1/rpc/thematic_review_finding_save",{"_payload":{"review_id":rid,"title":"Finding added after closure","severity":"low"}}))[1][:160])
asyncio.run(run(main))
