import sys,asyncio,re
from pathlib import Path
sys.path.insert(0,'/tmp/browser/m1011')
from lib import login, expect, BASE
from playwright.async_api import async_playwright
OUT=Path(__file__).parent
async def main():
 async with async_playwright() as p:
  b=await p.chromium.launch(headless=True)
  for key,path,check in [('pa1','/prudential/assessments','prudential'),('amlsup','/supervision/aml/assessments/bd2ed74c-c612-4f71-8bf5-2828d0a3cf9c','aml'),('inst1','/entity/supervisory-actions','actions'),('inst1','/post-license/new','post')]:
   ctx,page=await login(b,key)
   try:
    await page.goto(BASE+path,wait_until='domcontentloaded')
    if check=='prudential':
     await expect(page.get_by_role('heading',name='Supervisory Assessments',exact=True)).to_be_visible()
    elif check=='aml':
     await expect(page.get_by_role('tab',name='Review & decision',exact=True)).to_be_visible()
     await page.get_by_role('tab',name='Review & decision',exact=True).click()
     tp=page.get_by_role('tabpanel'); await expect(tp.get_by_text('Loading the governed review record')).to_have_count(0)
     await expect(tp.get_by_text('HIGH',exact=True).first).to_be_visible()
    elif check=='actions':
     h=page.get_by_test_id('action-responses-SA-M1011-001'); await expect(h).to_be_visible()
     await expect(h.get_by_text('Regulator review - Accepted',exact=True)).to_be_visible()
     await expect(h.get_by_text('1 supporting document(s) attached',exact=True)).to_be_visible()
     for text in ['SA-M1011-002','SA-M1011-003','SA-M1011-004','management commitment']:await expect(page.get_by_text(text)).to_have_count(0)
    else:
     await expect(page.get_by_role('heading',name='New Post-License Application',exact=True)).to_be_visible()
    await page.screenshot(path=str(OUT/(check+'.png')))
    print('PASS smoke',check,page.url)
    (OUT/(check+'.aria.txt')).write_text(await page.locator('main').aria_snapshot())
   except Exception:
    print('FAILED',check,page.url);print(await page.locator('body').aria_snapshot());await page.screenshot(path=str(OUT/'failure.png'));raise
   finally:await ctx.close()
  await b.close()
asyncio.run(main())
