from lib import *
from peek import settle
import api
async def main(b):
    _,p=await login(b,"admin"); m=p.locator("main")
    await p.goto(BASE+"/admin/operating-structure"); await settle(p); print([t for t in await p.get_by_role("tab").all_inner_texts()]); 
    await p.goto(BASE+"/entities/be920dc6-9f78-43c4-b787-9e431d91d105"); await settle(p); print(p.url,(await m.inner_text()).replace("\n"," | ")[:1800]); print([t for t in await p.get_by_role("tab").all_inner_texts()],[x for x in await m.get_by_role("button").all_inner_texts()])
    await p.goto(BASE+"/admin/users"); await settle(p); await m.get_by_placeholder(re.compile("Search by name")).fill("Caleb"); await p.wait_for_timeout(900); await m.get_by_role("row").filter(has_text="officer-103").get_by_role("button",name="Row actions").click(); print(clean(await p.get_by_role("menu").aria_snapshot()))
    await p.get_by_role("menuitem",name=re.compile("Edit",re.I)).first.click(); await p.wait_for_timeout(2000); await snap(p,3000)
run(main)
