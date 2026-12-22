from pkg import *
SRC='5dcc6999-7740-476a-b549-98537ad585c2'
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        pid=await new_version(page,SRC,"1.1","Version 1.1 binds the methodology, its scoring set-up and the 2027 assessment programmes.")
        open("r_pkg11.txt","w").write(pid); print("PKG11",pid)
        tp=page.get_by_role("tabpanel"); print((await tp.aria_snapshot())[:2500])
        await bind(page,"Methodology","AML-CFT-RBA","Bind the methodology version in force.")
        await bind(page,"Calculation policy","AML-CFT-RBA","Bind the approved scoring set-up of the bound methodology.")
        await bind(page,"Assessment programme","FSRA-AML-PROG-2027","Bind the 2027 programme package.")
        await submit(page)
        await expect(page.get_by_role("button",name="Approve Profile")).to_be_disabled()
        print("submitted; maker Approve disabled")
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await approve_activate(page,pid)
        print("package 1.1 activated")
        await page.screenshot(path=str(SHOTS/"c1_pkg11.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
