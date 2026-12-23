import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from run import session, CID, URL, buttons
from s3h import transition
NEW='7d5d8c2f-d30a-48de-a6a3-86eaf0c29e8f'
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-maker@qa.olras.invalid')
        await pg.goto(URL+NEW)
        await expect(pg.get_by_role('button',name='Save dates')).to_be_visible(timeout=20000)
        await expect(pg.get_by_text('Unsaved changes')).to_have_count(0)
        await pg.locator('#pc-eff-from').fill('2027-01-01')
        await expect(pg.get_by_role('button',name='Save dates')).to_be_enabled()
        await pg.get_by_role('button',name='Save dates').click()
        await expect(pg.get_by_text('Period of effect saved').first).to_be_visible(timeout=15000)
        await transition(pg,'Submit for approval','Version 1.1 submitted for independent approval.')
        await expect(pg.get_by_role('button',name='Return to draft',exact=True)).to_be_visible(timeout=15000)
        print('maker on submitted v1.1:',await buttons(pg))
        await b.close()
asyncio.run(main())
