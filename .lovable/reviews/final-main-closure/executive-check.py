import asyncio
from playwright.async_api import async_playwright,expect
from lovable_playwright_defaults import signed_in_context
expect.set_options(timeout=15000)
async def main():
 async with async_playwright() as p:
  browser=await p.chromium.launch(headless=True)
  context=await signed_in_context(browser,viewport={'width':1280,'height':1800});page=await context.new_page()
  page.on('pageerror',lambda e:print('PAGEERROR:',e))
  try:
   await page.goto('http://localhost:8080/executive',wait_until='domcontentloaded')
   await expect(page.get_by_role('heading',name='Access Denied',exact=True)).to_be_visible()
   await page.screenshot(path='/tmp/browser/executive-route-check/denied.png')
   print('PASS: current institution user remains refused by executive route')
  except Exception:
   print('FAILED at',page.url);print(await page.locator('body').aria_snapshot());raise
  await browser.close()
asyncio.run(main())
