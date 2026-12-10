from lib import *
async def main(b):
    ctx,page=await login(b, 'superadmin')
    for path in sys.argv[1:]:
        await page.goto(BASE+path, wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible()
        try:
            await expect(page.get_by_role("progressbar")).to_have_count(0, timeout=5000)
        except Exception: pass
        print("=====", path, page.url)
        s=await page.locator("main").aria_snapshot()
        print(s[:int(os.environ.get("N","3500"))])
        await page.screenshot(path=f"/tmp/browser/ev39/x_{path.strip('/').replace('/','_')}.png")
asyncio.run(run(main))
