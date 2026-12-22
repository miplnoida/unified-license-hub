from q1_fact import sect, rec
from n_lib import *
A=open('r_a3.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        await expect(tp.get_by_text("1 of 1 recorded")).to_be_visible()
        x=await tp.aria_snapshot(); i=x.find("Fact provenance"); print("READINESS:",x[i-80:i+420])
        print((await sect(tp))[:3500])
    except Exception: await fail(page,"q2"); raise
asyncio.run(run(main))
