import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from run import session, CID, URL, buttons
async def transition(pg,button,reason):
    await pg.get_by_role('button',name=button,exact=True).click()
    await pg.locator('#pc-rationale').fill(reason)
    await pg.get_by_role('dialog').get_by_role('button',name='Confirm').click()
    await expect(pg.get_by_role('dialog')).to_have_count(0,timeout=15000)
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-maker@qa.olras.invalid')
        await pg.goto(URL+CID)
        await expect(pg.get_by_role('heading',name='History')).to_be_visible(timeout=20000) if False else None
        await expect(pg.get_by_text('Period of effect').first).to_be_visible(timeout=20000)
        if await pg.get_by_role('button',name='Submit for approval',exact=True).count():
            await transition(pg,'Submit for approval','Submitted for independent approval at QA-B1.')
        await expect(pg.get_by_text('Submitted').first).to_be_visible(timeout=15000)
        print('maker buttons after submit',await buttons(pg))
        await b.close()
        b,pg=await session(p,'qa-m01-policy-approver@qa.olras.invalid')
        await pg.goto(BASE+'/admin/supervisory-policy-components')
        await expect(pg.get_by_text('Waiting for approval').first).to_be_visible(timeout=20000)
        await pg.goto(URL+CID)
        await expect(pg.get_by_role('button',name='Approve',exact=True)).to_be_visible(timeout=20000)
        print('approver buttons',await buttons(pg))
        await transition(pg,'Approve','Reviewed against the QA-B1 prudential follow-up standard.')
        await expect(pg.get_by_role('button',name='Activate',exact=True)).to_be_visible(timeout=15000)
        await transition(pg,'Activate','Brought into force for QA-B1 prudential work.')
        await expect(pg.get_by_role('button',name='Retire',exact=True)).to_be_visible(timeout=15000)
        print('approver buttons after activate',await buttons(pg))
        t=await pg.locator('main').inner_text(); i=t.find('History'); print(t[:600]); print(t[i:i+900])
        await b.close()
asyncio.run(main())
