from lib import *
async def main(b):
    for k in ["rs","inst1"]:
        ctx,page=await login(b,k)
        try:
            await expect(page.get_by_role("navigation").first).to_be_visible()
            await page.screenshot(path=str(SHOTS/f"login_{k}.png"))
        except Exception:
            await fail(page); raise
        await ctx.close()
asyncio.run(run(main))
