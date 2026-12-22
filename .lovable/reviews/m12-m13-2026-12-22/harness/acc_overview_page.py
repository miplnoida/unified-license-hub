import sys; sys.path.insert(0,'/tmp/browser/m1213acc')
from lib import *
async def main(b):
    mid=json.loads(open('/tmp/browser/m1213acc/ids.json').read())["m"]
    for k in ["oos","ro"]:
        _,pg=await login(b,k)
        try:
            await pg.goto(BASE+f"/entities/{mid}",wait_until="domcontentloaded")
            m=pg.locator("main"); await expect(m).to_contain_text(re.compile("REGULATED ENTITY|Access|not available|denied|permission|could not",re.I),timeout=30000); await expect(m.locator(".animate-pulse")).to_have_count(0,timeout=30000)
            if k=="ex2": await expect(m).to_contain_text("open findings")
            t=(await m.inner_text()).replace("\n"," | ")
            print(f"--- {k}: 'open findings' on page: {'open findings' in t}; fragments:",re.findall(r"[^|]*open findings[^|]*",t)[:4], "| EXM refs:",sorted(set(re.findall(r"EXM-2026-\d+",t))))
            print("    page start:",t[:300])
            await pg.screenshot(path=str(SHOTS/f"scr_overview_{k}.png"))
        except Exception as e:
            print("SECTION FAILED",k,str(e)[:400]); await fail(pg,f"scr_fail_{k}")
        await pg.context.close()
asyncio.run(run(main))
