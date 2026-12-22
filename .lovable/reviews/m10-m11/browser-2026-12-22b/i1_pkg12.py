from pkg import *
SRC='df8d1d5a-0d62-43e4-a989-077f657f49dd'
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        pid=await new_version(page,SRC,"1.2","Version 1.2 binds the certification methodology version 11 and its scoring set-up.")
        open("r_pkg12.txt","w").write(pid); print("PKG12",pid)
        await bind(page,"Methodology",re.compile(r"AML_TECH_CERT_METHOD.*11"),"Bind certification methodology version 11, the version in force.")
        await bind(page,"Calculation policy",re.compile(r"AML_TECH_CERT_METHOD"),"Bind the approved scoring set-up of methodology version 11.")
        print((await page.get_by_role("tabpanel").inner_text())[:1500])
        await submit(page)
        await expect(page.get_by_role("button",name="Approve Profile")).to_be_disabled()
        print("submitted; maker Approve disabled")
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await approve_activate(page,pid); print("package 1.2 activated"); await page.screenshot(path=str(SHOTS/"i1_pkg12.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
