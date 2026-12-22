from lib import *
import sys
A=open(sys.argv[1]).read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        await page.goto(BASE+"/supervision/aml/assessments/"+A,wait_until="domcontentloaded")
        tp=page.get_by_role("tabpanel")
        await expect(tp.get_by_text("Loading the methodology working file")).to_have_count(0,timeout=40000)
        await expect(tp.get_by_text("Loading platform decision")).to_have_count(0,timeout=40000)
        await tp.get_by_role("button",name=re.compile("TEST ONLY control dimension")).click()
        await tp.get_by_role("button",name=re.compile("AML_TECH_CERT_INHERENT weight 40")).click()
        x=await tp.aria_snapshot(); i=x.find("Working file completion"); print(x[i:i+12000])
        await page.screenshot(path=str(SHOTS/"m0.png"))
    except Exception: await fail(page,"m0"); raise
asyncio.run(run(main))
