import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from run import session, CID, URL, buttons
from s3h import transition
NEW='7d5d8c2f-d30a-48de-a6a3-86eaf0c29e8f'
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-approver@qa.olras.invalid')
        await pg.goto(BASE+'/admin/supervisory-policy-components')
        await expect(pg.get_by_text('Waiting for approval').first).to_be_visible(timeout=20000)
        print('queue:',await pg.get_by_text(re.compile('Waiting for approval')).first.inner_text())
        await pg.goto(URL+NEW)
        await expect(pg.get_by_role('button',name='Approve',exact=True)).to_be_visible(timeout=20000)
        await transition(pg,'Approve','Shorter follow-up period reviewed and agreed.')
        await expect(pg.get_by_role('button',name='Activate',exact=True)).to_be_visible(timeout=15000)
        await transition(pg,'Activate','Version 1.1 brought into force; replaces 1.0.')
        await expect(pg.get_by_role('button',name='Retire',exact=True)).to_be_visible(timeout=15000)
        await pg.reload()
        await expect(pg.get_by_text('Period of effect').first).to_be_visible(timeout=20000)
        t=await pg.locator('main').inner_text(); print('v1.1 after reload:',' | '.join(t.split('\n')[:40])[:900])
        await pg.goto(URL+CID)
        await expect(pg.get_by_text('Superseded').first).to_be_visible(timeout=20000)
        t=await pg.locator('main').inner_text(); print('v1.0 after reload:',' | '.join(t.split('\n')[:40])[:900]); print('v1.0 buttons',await buttons(pg))
        await pg.goto(BASE+'/admin/supervisory-policy-components')
        await expect(pg.get_by_role('row').nth(1)).to_be_visible(timeout=20000)
        print('register rows:',await pg.get_by_role('row').all_inner_texts())
        await b.close()
        for who in ('qa-m01-read-only@qa.olras.invalid','qa-m01-policy-approver-other@qa.olras.invalid'):
            b,pg=await session(p,who)
            await pg.goto(URL+CID)
            await expect(pg.locator('main')).to_be_visible(timeout=20000)
            await expect(pg.get_by_text(re.compile('Access Denied|could not be loaded|outside your')).first).to_be_visible(timeout=20000)
            print(who,'->',(await pg.locator('main').inner_text())[:300].replace('\n',' | '))
            await b.close()
asyncio.run(main())
