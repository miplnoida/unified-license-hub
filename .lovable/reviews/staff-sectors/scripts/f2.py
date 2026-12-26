from o1 import *
async def main(b):
    ref=sys.argv[1]; name=sys.argv[2]
    c,p=await login(b,"fin"); m=p.locator("main"); await p.goto(BASE+"/payments",wait_until="domcontentloaded"); await ready(p); row=m.get_by_role("row").filter(has_text=ref); await expect(row).to_be_visible(); await row.get_by_role("button",name="Row actions").click(); mn=p.get_by_role("menu"); await expect(mn).to_be_visible(); print(clean(await mn.aria_snapshot()))
    it=mn.get_by_role("menuitem",name=re.compile("Verify|Review|View",re.I)).first; await it.click(); await p.wait_for_timeout(2500); d=p.get_by_role("dialog"); print(p.url); print(clean(await (d.first if await d.count() else m).aria_snapshot())[:3000]); await shot(p,name)
run(main)
