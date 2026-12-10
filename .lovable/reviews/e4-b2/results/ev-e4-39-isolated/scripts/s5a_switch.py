from lib import *
async def main(b):
    ctx,page=await login(b, 'superadmin')
    await page.goto(BASE+"/dashboard", wait_until="domcontentloaded")
    cb=page.get_by_role("combobox").filter(has_text="Apex Commercial Bank")
    await cb.click()
    await page.get_by_role("option", name="Co-operatives Supervision Division", exact=True).click()
    await expect(page.get_by_role("combobox").filter(has_text="Co-operatives Supervision")).to_be_visible()
    await ctx.storage_state(path=str(STATE/"superadmin.json"))
    await page.reload(wait_until="domcontentloaded")
    await expect(page.get_by_role("combobox").filter(has_text="Co-operatives Supervision")).to_be_visible()
    print("active regulator switched and remembered")
asyncio.run(run(main))
