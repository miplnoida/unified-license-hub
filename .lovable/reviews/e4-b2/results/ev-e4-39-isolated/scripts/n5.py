from lib import *
import re, subprocess
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
async def main(b):
    for who,app in [("regB","1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"),("regA","4411fd39-0086-49c1-957c-07e9cf160364")]:
        pay=q(f"select id from payments where application_id='{app}'")
        ctx,page=await login(b, who); m=page.locator("main")
        await page.goto(BASE+"/payments", wait_until="domcontentloaded"); await page.wait_for_timeout(3500)
        print(f"== {who} /payments ->", page.url.replace(BASE,""), "| rows:", [" | ".join(r.split())[:200] for r in await m.get_by_role("row").all_inner_texts()][1:4])
        print("   buttons:", sorted(set(x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search("Receipt|Invoice|Download|View", x))))
        await page.screenshot(path=f"shots/n5_{who}_payments.png")
        await page.goto(BASE+f"/payments/{pay}", wait_until="domcontentloaded"); await page.wait_for_timeout(3500)
        print("   detail ->", page.url.replace(BASE,"").replace(pay,"{id}"), "| text:", " ".join((await m.inner_text()).split())[:500])
        print("   detail buttons:", sorted(set(x.strip() for x in await m.get_by_role("button").all_inner_texts() if x.strip())))
        await page.screenshot(path=f"shots/n5_{who}_payment_detail.png")
        if who=="regB":
            other=q("select id from payments where application_id='4411fd39-0086-49c1-957c-07e9cf160364'")
            await page.goto(BASE+f"/payments/{other}", wait_until="domcontentloaded"); await page.wait_for_timeout(3500)
            print("   regB opens A's payment by URL ->", " ".join((await m.inner_text()).split())[:200])
            await page.screenshot(path="shots/n5_regB_opens_A_payment.png")
        await ctx.close()
asyncio.run(run(main))
