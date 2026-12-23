import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from run import session, CID, URL, buttons
from s3h import transition
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-maker@qa.olras.invalid')
        await pg.goto(URL+CID)
        await expect(pg.get_by_role('button',name='New version',exact=True)).to_be_visible(timeout=20000)
        print('maker on active v1.0:',await buttons(pg), '| immutable note:', await pg.get_by_text('Approved configuration is immutable').count())
        await pg.get_by_role('button',name='New version',exact=True).click()
        await pg.locator('#pc-newversion').fill('1.1')
        await pg.locator('#pc-version-rationale').fill('Follow-up reviews shortened from 20 to 15 business days.')
        await pg.get_by_role('dialog').get_by_role('button',name=re.compile('Create')).click()
        await expect(pg).not_to_have_url(URL+CID,timeout=15000)
        new=pg.url.rsplit('/',1)[1]; print('NEW',new)
        await expect(pg.get_by_role('button',name='Save draft')).to_be_visible(timeout=20000)
        await pg.locator('#pc-0-duration_days').fill('15')
        await pg.get_by_role('button',name='Save draft').click()
        await expect(pg.get_by_text('Draft saved').first).to_be_visible(timeout=15000)
        await pg.locator('#pc-eff-from').fill('2027-01-01'); await pg.locator('#pc-eff-to').fill('')
        await pg.get_by_role('button',name='Save dates').click()
        await expect(pg.get_by_text('Period of effect saved').first).to_be_visible(timeout=15000)
        await transition(pg,'Submit for approval','Version 1.1 submitted for independent approval.')
        await expect(pg.get_by_role('button',name='Return to draft',exact=True)).to_be_visible(timeout=15000)
        print('maker on submitted v1.1:',await buttons(pg))
        open('/tmp/browser/p3/new_id','w').write(new)
        await b.close()
asyncio.run(main())
