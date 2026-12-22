import sys,asyncio,re
from pathlib import Path
sys.path.insert(0,'/tmp/browser/m1011')
from lib import login, expect, BASE
from playwright.async_api import async_playwright
OUT=Path(__file__).parent
FID=Path('/tmp/browser/m1011/r_filing.txt').read_text().strip().split('/')[-1]
async def main():
 async with async_playwright() as p:
  b=await p.chromium.launch(headless=True)
  for key,path,check in [('pa1','/returns/filings/'+FID,'return'),('amlsup','/supervision/aml/assessments/aa5898ee-fd14-431f-8c88-f0bb7ad67a1c','legacy')]:
   ctx,page=await login(b,key)
   try:
    await page.goto(BASE+path,wait_until='domcontentloaded')
    if check=='return':
     await page.get_by_role('tab',name=re.compile('^Metrics')).click()
     tp=page.get_by_role('tabpanel'); row=tp.get_by_role('row',name='EQUITY_ASSETS_RATIO Equity to Assets Ratio 12.5 % AVAILABLE CALCULATED',exact=True)
     await expect(row).to_be_visible()
     await expect(row.get_by_role('cell',name='12.5',exact=True)).to_be_visible()
    else:
     await page.get_by_role('tab',name='Review & decision',exact=True).click()
     tp=page.get_by_role('tabpanel'); await expect(tp.get_by_text('Fact sources require correction',exact=True)).to_be_visible()
     await expect(tp.get_by_role('button',name='Approve assessment',exact=True)).to_be_disabled()
    await page.screenshot(path=str(OUT/(check+'.png')));print('PASS focused smoke',check)
    (OUT/(check+'.aria.txt')).write_text(await page.locator('main').aria_snapshot())
   except Exception:
    print('FAILED',check,page.url);print(await page.locator('body').aria_snapshot());await page.screenshot(path=str(OUT/'focused-failure.png'));raise
   finally:await ctx.close()
  await b.close()
asyncio.run(main())
