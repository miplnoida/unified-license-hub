import asyncio
from pathlib import Path
from playwright.async_api import async_playwright, expect
from lovable_playwright_defaults import signed_in_context
expect.set_options(timeout=15000)
async def main():
 async with async_playwright() as p:
  browser=await p.chromium.launch(headless=True)
  context=await signed_in_context(browser,viewport={'width':1280,'height':1800})
  page=await context.new_page()
  page.on('pageerror',lambda e:print('PAGEERROR:',e))
  try:
   await page.goto('http://localhost:8080/profile',wait_until='domcontentloaded')
   await expect(page.get_by_role('heading',name='Profile',exact=True)).to_be_visible()
   await page.get_by_role('tab',name='Change Password',exact=True).click()
   await expect(page.get_by_role('button',name='Update Password',exact=True)).to_be_visible()
   await page.get_by_role('button',name='Update Password',exact=True).click()
   await expect(page.get_by_label('Current Password',exact=True)).to_have_attribute('aria-invalid','true')
   await expect(page.get_by_label('New Password',exact=True)).to_have_attribute('aria-invalid','true')
   await expect(page.get_by_label('Confirm New Password',exact=True)).to_have_attribute('aria-invalid','true')
   await page.screenshot(path='/tmp/browser/final-readiness/profile-validation.png')
   print('PASS: profile blank-password validation; no credentials changed')
  except Exception:
   print('FAILED at',page.url);print(await page.locator('body').aria_snapshot())
   await page.screenshot(path='/tmp/browser/final-readiness/failure.png');raise
  await browser.close()
asyncio.run(main())
