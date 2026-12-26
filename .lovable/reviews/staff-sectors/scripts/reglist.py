from e13 import *
async def main(b):
    _,s=await login(b,"m-supervisor"); s.on("requestfinished",lambda r: asyncio.ensure_future(t(r)))
    async def t(r):
        if "8001" in r.url and r.timing["responseEnd"]>1500: print(int(r.timing["responseEnd"]),r.url.split("8001")[-1][:160])
    await s.goto(BASE+"/supervision/examinations"); await s.wait_for_timeout(12000); print((await s.locator("main").inner_text())[:700]); print(await s.locator("main .animate-spin, main .animate-pulse").count()); await shot(s,"exam-register")
run(main)
