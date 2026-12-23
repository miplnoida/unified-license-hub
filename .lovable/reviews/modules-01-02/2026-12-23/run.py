import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
CID='a56ae7e6-0964-4e50-b309-256fd00dc382'
URL=BASE+'/admin/supervisory-policy-components/'
async def session(p,email):
    b,c,pg=await start(p); await login(pg,email)
    await expect(pg).not_to_have_url(BASE+'/login',timeout=20000); return b,pg
async def transition(pg,button,reason,ok_text):
    await pg.get_by_role('button',name=button,exact=True).click()
    await pg.locator('#pc-rationale').fill(reason)
    await pg.get_by_role('dialog').get_by_role('button').filter(has_not_text='Cancel').filter(has_not_text='Close').last.click()
    await expect(pg.get_by_text(ok_text).first).to_be_visible(timeout=15000)
async def buttons(pg):
    return [t for t in await pg.locator('main').get_by_role('button').all_inner_texts() if t in('Submit for approval','Return to draft','Approve','Activate','Retire','New version','Save draft','Save dates')]
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-maker@qa.olras.invalid')
        await pg.goto(URL+CID)
        await expect(pg.get_by_role('button',name='Save dates')).to_be_visible(timeout=20000)
        # conflicting dates refused
        await pg.locator('#pc-eff-from').fill('2027-01-01'); await pg.locator('#pc-eff-to').fill('2026-12-01')
        await pg.get_by_role('button',name='Save dates').click()
        await expect(pg.get_by_text('Save refused').first).to_be_visible(timeout=15000)
        print('B-dates refusal:', await pg.get_by_text('applies until').first.inner_text())
        await pg.locator('#pc-eff-from').fill('2026-12-23'); await pg.locator('#pc-eff-to').fill('2027-12-31')
        await pg.get_by_role('button',name='Save dates').click()
        await expect(pg.get_by_text('Period of effect saved').first).to_be_visible(timeout=15000)
        # submit with no entries refused (invalid version)
        print('buttons empty draft',await buttons(pg))
        await pg.get_by_role('button',name=re.compile('^Add')).click()
        await pg.locator('#pc-0-rule_code').fill('PRU-FOLLOWUP-01')
        await pg.locator('#pc-0-stage').fill('Follow-up review')
        await pg.locator('#pc-0-duration_days').fill('20')
        await pg.locator('#pc-0-calendar_mode').click(); await pg.get_by_role('option',name='Business Days',exact=True).click()
        await pg.locator('#pc-0-breach_severity').click(); await pg.get_by_role('option',name='Medium',exact=True).click()
        await pg.locator('#pc-0-warning_percentage').fill('75')
        await pg.get_by_role('button',name='Save draft').click()
        await expect(pg.get_by_text('Draft saved').first).to_be_visible(timeout=15000)
        print('outstanding:', await pg.get_by_text('Outstanding before').count())
        print('buttons saved draft',await buttons(pg))
        await transition(pg,'Submit for approval','Submitted for independent approval at QA-B1.','Recorded')
        await expect(pg.get_by_role('button',name='Submit for approval')).to_have_count(0)
        print('maker buttons after submit',await buttons(pg))
        await b.close()
        b,pg=await session(p,'qa-m01-policy-approver@qa.olras.invalid')
        await pg.goto(BASE+'/admin/supervisory-policy-components')
        await expect(pg.get_by_text('Waiting for approval').first).to_be_visible(timeout=20000)
        await pg.goto(URL+CID)
        await expect(pg.get_by_role('button',name='Approve',exact=True)).to_be_visible(timeout=20000)
        print('approver buttons',await buttons(pg))
        await transition(pg,'Approve','Reviewed against the QA-B1 prudential follow-up standard.','Recorded')
        await expect(pg.get_by_role('button',name='Activate',exact=True)).to_be_visible(timeout=15000)
        await transition(pg,'Activate','Brought into force for QA-B1 prudential work.','Recorded')
        await expect(pg.get_by_role('button',name='Activate',exact=True)).to_have_count(0)
        print('approver buttons after activate',await buttons(pg))
        print((await pg.locator('main').aria_snapshot())[:3000])
        await b.close()
if __name__=="__main__": asyncio.run(main())
