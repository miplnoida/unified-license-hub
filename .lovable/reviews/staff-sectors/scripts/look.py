from lib import *
async def main(b):
    ctx,page=await login(b,sys.argv[1])
    for p in sys.argv[2:]:
        await page.goto(BASE+p,wait_until="domcontentloaded"); await page.wait_for_timeout(3500); print("=====",p,"->",page.url.replace(BASE,"")); await snap(page,int(os.environ.get("N","4000"))); await shot(page,"look")
run(main)
