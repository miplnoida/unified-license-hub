from lib import *
async def main(b):
    ctx,page=await login(b,'primaryA'); m=page.locator("main")
    for path in ["/licenses","/dashboard","/entity/profile","/my-institution"]:
        await page.goto(BASE+path, wait_until="domcontentloaded"); await page.wait_for_timeout(3500)
        txt=" ".join((await m.inner_text()).split())
        print(path,"->",page.url.replace(BASE,""),"| LIC shown:", "LIC-2026-000001" in txt, "|", txt[:260])
    await page.goto(BASE+"/licenses", wait_until="domcontentloaded"); await page.wait_for_timeout(3000); await page.screenshot(path="shots/y2_primary_licences.png")
asyncio.run(run(main))
