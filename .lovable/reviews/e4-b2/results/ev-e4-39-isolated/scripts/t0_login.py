from lib import *
async def main(b):
    for who in ['superadmin','applicant_a','reviewer']:
        ctx,page=await login(b, who, fresh=True)
        print(who, '->', page.url)
        await expect(page.locator("nav, aside").first).to_be_visible()
        await page.screenshot(path=f"/tmp/browser/ev39/login_{who}.png")
        links=await page.locator("aside a, nav a").all_inner_texts()
        print(who, [l.strip() for l in links if l.strip()][:80])
        await ctx.close()
asyncio.run(run(main))
