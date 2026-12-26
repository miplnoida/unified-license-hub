from lib import *
async def main(b):
    ctx,page=await login(b,"admin"); await page.goto(BASE+"/admin/registration-review/568d0e88-5399-4578-a0d7-2642c61f65f3",wait_until="domcontentloaded"); await ready(page); await expect(page.get_by_text("Workflow diagnostics").first).to_be_visible(); await page.wait_for_timeout(1500); await ctl(page); await shot(page,"look")
    s=await page.locator("main").aria_snapshot(); print(s[s.index("Super Admin Review Step 1"):][:3500])
run(main)
