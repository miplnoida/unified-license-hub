from asmt import *
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        aid=await create(page); open("r_a1.txt","w").write(aid); print("A1",aid)
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        s=await page.locator("main").aria_snapshot(); i=s.find("heading"); print(s[i:i+3500])
        await page.screenshot(path=str(SHOTS/"d1_a1.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
