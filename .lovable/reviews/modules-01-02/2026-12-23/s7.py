import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from run import session, URL, buttons
from s3h import transition
T=open('/tmp/browser/p3/temp_id').read().strip()
async def main():
    async with async_playwright() as p:
        b,pg=await session(p,'qa-m01-policy-approver@qa.olras.invalid')
        await pg.goto(URL+T)
        await expect(pg.get_by_role('button',name='Approve',exact=True)).to_be_visible(timeout=20000)
        await transition(pg,'Approve','Reviewed and agreed for QA-B1.')
        await expect(pg.get_by_role('button',name='Retire',exact=True)).to_be_visible(timeout=15000)
        await transition(pg,'Retire','Withdrawn: on-site follow-up is covered by the main deadline policy.')
        await expect(pg.get_by_text('Retired').first).to_be_visible(timeout=15000)
        await pg.reload()
        await expect(pg.get_by_text('Retired').first).to_be_visible(timeout=20000)
        print('retired; buttons now:',await buttons(pg))
        await b.close()
asyncio.run(main())
