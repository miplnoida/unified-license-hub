from ex import *
import ex
E=ex.setexam("exam_m"); eid=E.split("/")[-1]
async def main(b):
    cur=None
    try:
        _,ex2=await login(b,"ex2"); cur=ex2
        p=await show(ex2,E,"Overview",1500)
        p=await show(ex2,E,"Current step",1500)
        p=await show(ex2,E,"Team",600)
        print("tabs:",await ex2.get_by_role("tab").all_inner_texts())
        await ex2.screenshot(path=str(SHOTS/"o1.png"))
    except Exception:
        await fail(cur,"o1"); raise
asyncio.run(run(main))
