from ex import *
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        p=await show(ex1,EW); 
        p=await show(ex1,EW,"Team",2500)
    except Exception:
        await fail(cur,"t1302"); raise
asyncio.run(run(main))
