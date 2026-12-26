from e13 import *
async def pick(p,name,opt):
    await p.get_by_role("combobox",name=name).click(); o=p.get_by_role("option"); n=await o.all_inner_texts(); 
    await (o.filter(has_text=opt).first if opt else o.nth(1)).click(); return n[:6]
async def main(b):
    _,p=await login(b,"m-complaints"); await p.goto(BASE+"/complaints/internal/new"); await settle(p)
    await p.get_by_role("button",name="Record complaint").click(); await p.wait_for_timeout(700); print("empty:",await toasts(p),[x for x in await p.locator("main [role=alert], main .text-destructive").all_inner_texts()][:4],p.url)
    tb=p.locator("main").get_by_role("textbox"); await tb.nth(0).fill("Loan charges applied twice in November"); await tb.nth(1).fill("The customer reports that the November loan charge was taken twice and has not been refunded after two requests.")
    await p.locator("main").get_by_role("combobox").filter(has_text="Select regulated entity").click(); await p.keyboard.type("Soufriere"); await p.wait_for_timeout(900); print("entities:",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name=re.compile("Soufriere")).first.click()
    print("types",await pick(p,"Complaint type",None)); print("cat",await pick(p,"Conduct category",None))
    await p.get_by_role("button",name="Record complaint").click(); await p.wait_for_timeout(3000); print(await toasts(p),p.url); await settle(p); print((await p.locator("main").inner_text()).replace("\n"," | ")[:900]); await shot(p,"C-01-recorded")
if __name__=="__main__": run(main)
