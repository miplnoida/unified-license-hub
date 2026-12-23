import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from run import session, CID, URL, buttons
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-maker@qa.olras.invalid')
        await pg.goto(URL+CID)
        await expect(pg.get_by_role('button',name='Save draft')).to_be_visible(timeout=20000)
        await pg.get_by_role('button',name='Remove entry 2').click()
        await pg.get_by_role('button',name='Save draft').click()
        await expect(pg.get_by_text('Draft saved').first).to_be_visible(timeout=15000)
        await pg.get_by_role('button',name='Submit for approval',exact=True).click()
        await pg.locator('#pc-rationale').fill('Submitted for independent approval at QA-B1.')
        print(await pg.get_by_role('dialog').get_by_role('button').all_inner_texts())
        await pg.get_by_role('dialog').get_by_role('button',name=re.compile('Confirm|Submit|Record')).click()
        await expect(pg.locator('[role=status], li[role=status], [data-sonner-toast]').first).to_be_visible(timeout=15000)
        print(await pg.locator('[role=status], [data-sonner-toast]').all_inner_texts())
        print(await pg.get_by_role('region').all_inner_texts())
        await b.close()
asyncio.run(main())
