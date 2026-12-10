from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"; WHO=os.environ.get("WHO","reviewer"); TAB=os.environ.get("TAB","")
async def dump(loc, n=3000, frm=None):
    s=await loc.aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "listitem" not in l and "link \"" not in l)
    if frm and frm in s: s=s[s.index(frm):]
    print(s[:n])
async def main(b):
    ctx,page=await login(b, WHO); page.set_default_timeout(15000)
    m=page.locator("main")
    try:
        await page.goto(BASE+"/applications/queue", wait_until="domcontentloaded")
        await page.wait_for_timeout(3000)
        print("QUEUE url:", page.url.replace(BASE,""), "| rows with APP-2026-000001:", await m.get_by_role("row").filter(has_text="APP-2026-000001").count(), "| h1:", await m.locator("h1").first.inner_text())
        await page.screenshot(path=f"shots/k1_{WHO}_queue.png")
        await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
        await page.wait_for_timeout(2500)
        tabs=await m.get_by_role("tab").all_inner_texts(); print("TABS:", [t.strip() for t in tabs])
        print("BUTTONS:", [x.strip().replace("\n"," ")[:40] for x in await m.get_by_role("button").all_inner_texts() if x.strip()])
        if TAB:
            await m.get_by_role("tab", name=re.compile(TAB)).first.click(); await page.wait_for_timeout(2500)
            await dump(m.get_by_role("tabpanel"), int(os.environ.get("N","4000")))
        await page.screenshot(path=f"shots/k1_{WHO}_detail_{TAB or 'default'}.png")
    except Exception:
        print("FAILED at", page.url); await dump(m, 2500); raise
asyncio.run(run(main))
