from h import *
async def transition(pg,button,reason):
    await pg.get_by_role('button',name=button,exact=True).click()
    await pg.locator('#pc-rationale').fill(reason)
    await pg.get_by_role('dialog').get_by_role('button',name='Confirm').click()
    await expect(pg.get_by_role('dialog')).to_have_count(0,timeout=15000)
