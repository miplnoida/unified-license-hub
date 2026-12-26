from e13 import *
async def main(b):
    _,p=await login(b,"m-institution-c"); await p.goto(BASE+"/entity/returns"); await settle(p)
    await p.get_by_role("button",name="New Return").first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); await p.wait_for_timeout(1200)
    for i in range(6):
        cb=d.get_by_role("combobox"); n=await cb.count(); done=True
        for k in range(n):
            t=await cb.nth(k).inner_text()
            if t.startswith("Select"): await cb.nth(k).click(); o=p.get_by_role("option"); L=await o.all_inner_texts(); print(t,L); await (o.filter(has_text=re.compile("Q2")) if any("Q2" in x for x in L) else o.filter(has_text="Quarterly") if any("Quarterly" in x for x in L) else o).first.click(); done=False; await p.wait_for_timeout(500); break
        if done: break
    print(await d.get_by_role("button").all_inner_texts()); await d.get_by_role("button").filter(has_text=re.compile("Start|Continue|Open|Return$|Begin")).last.click(); await p.wait_for_timeout(3500); await settle(p); print(p.url); open("/tmp/ss/filing","w").write(p.url.replace(BASE,"")); print((await p.locator("main").inner_text()).replace("\n"," | ")[:1500]); await ctl(p)
run(main)
