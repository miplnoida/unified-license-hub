from lib import *
from api import *
from peek import settle
from e13 import tst
E1="EXM-2026-00002"
async def mw(p,scope="My work"):
    await p.goto(BASE+"/my-work"); await settle(p)
    if scope!="My work": await p.get_by_role("button",name=re.compile("^"+scope)).first.click(); await settle(p)
async def rows(p,t="",k=6): 
    r=p.locator("tbody tr"); r=r.filter(has_text=t) if t else r; return [x.replace("\n"," ").replace("\t"," | ") for x in (await r.all_inner_texts())[:k]]
async def assign(p,row,who,note,me=False):
    await row.get_by_role("button",name="Assign item").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
    if me: await d.get_by_role("button",name=re.compile("Take|me",re.I)).first.click(); await expect(d).to_have_count(0); await settle(p); return (await toasts(p)) or 'dialog closed'
    b=d.get_by_role("button",name=re.compile("^Assign|^Pass",re.I)).last
    print("  without a note enabled:",await b.is_enabled()); await d.get_by_placeholder("Type a name").fill(who.split()[0]); await d.get_by_role("combobox",name="Assign to").click(); await p.get_by_role("option",name=who).click()
    await d.get_by_label("Note").fill(note); await b.click(); await expect(d).to_have_count(0); await settle(p); return (await toasts(p)) or 'dialog closed'
async def main(b):
    a=sys.argv
    _,s=await login(b,"m-supervisor"); _,x=await login(b,"m-examiner")
    if "list" in a:
        for w,p in(("supervisor",s),("examiner",x)):
            for sc in("My work","Unassigned","All work"): await mw(p,sc); print(w,sc); [print("   ",r[:210]) for r in await rows(p,"",14)]
        _,o=await login(b,"A"); await mw(o,"All work"); print("A"); [print("   ",r[:210]) for r in await rows(o,"",14)]
        await s.locator("tbody tr").first.get_by_role("button",name="Assign item").click(); await snap(s,1500)
if __name__=="__main__" and "list" in sys.argv: run(main)
