from r2_cycle import rtab
from n_lib import *
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await rtab(page)
        x=await tp.aria_snapshot(); i=x.find('heading "Submission for review"'); print(x[i:i+1500]); i=x.find("Blocking conditions"); print(x[i:i+700])
    except Exception: await fail(page,"r3"); raise
asyncio.run(run(main))
