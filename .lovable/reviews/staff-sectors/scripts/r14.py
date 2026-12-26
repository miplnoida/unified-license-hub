import api
from r13 import *
async def main(b):
    _,s=await login(b,"ret-sup"); await op(s,R); m=s.locator("main"); print("supervisor offered:",await acts(s))
    await m.get_by_role("combobox").filter(has_text="Assign owner").click(); o=s.get_by_role("option"); await expect(o.first).to_be_visible(); L=await o.all_inner_texts(); print("owners offered:",L)
    await o.filter(has_text="Adrian Felix").first.click(); await m.get_by_role("button",name="Assign",exact=True).click(); await s.wait_for_timeout(2500); print(await toasts(s)); await shot(s,"T09-04-B-owner")
    q("give it to another regulator's officer","ret-sup","returns_assign_filing",{"_filing_id":FID,"_owner_user_id":sql("select id from profiles where email='m09-returns-other@qa.olras.invalid'"),"_team":None})
    _,x=await login(b,"ret-1"); await op(x,R); print("level 1 officer offered:",await acts(x)); await shot(x,"T09-04-B-level1")
run(main)
