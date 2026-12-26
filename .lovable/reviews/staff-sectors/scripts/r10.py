from e13 import *
F=open("/tmp/ss/filing").read(); FID=F.split("/")[-1]
V=lambda: sql(f"select id from return_filing_versions where return_filing_id='{FID}' order by version_number desc limit 1")
async def fill(p):
    n=0
    for x in await p.locator("main input:not([disabled]):not([type=checkbox]):not([type=file]):not([type=radio]), main textarea:not([disabled])").all():
        if await x.is_visible() and not (await x.input_value()):
            ph=(await x.get_attribute("placeholder")) or ""; t=await x.get_attribute("type")
            try: await x.fill("2026-03-31" if "yyyy" in ph or t=="date" else "0"); n+=1
            except Exception as e: print("skip",str(e)[:80])
    return n
def q(l,w,fn,a): r=rpc(w,fn,a); m=(r[1].get('message') or r[1].get('error') or str(r[1])) if isinstance(r[1],dict) else str(r[1]); print(f"{l:44} {str(w):16} {r[0]} {m[:170]}")
async def main(b):
    _,p=await login(b,"m-institution-c"); await p.goto(BASE+F); await settle(p); m=p.locator("main")
    if "neg" in sys.argv:
        print("version",V()); q("submit with blank forms","m-institution-c","returns_submit_filing",{"_version_id":V(),"_declaration_accepted":True})
        await m.get_by_role("button",name="Mark form complete").click(); await p.wait_for_timeout(1500); print("mark blank form complete:",await toasts(p)); await shot(p,"T09-03-B-blank")
    for form in ("1. ","2. "):
        await m.get_by_role("button",name=re.compile("^"+re.escape(form))).click(); await settle(p); tot=0
        secs=[t for t in await m.get_by_role("button").all_inner_texts() if re.match(r"^[A-Z]\n?\s?\d",t) or re.match(r"^[A-Z]\s",t)]; print(form,"sections",len(secs))
        for i in range(max(1,len(secs))):
            tot+=await fill(p)
            nx=m.get_by_role("button",name="Next",exact=True)
            if await nx.count() and await nx.is_enabled(): await nx.click(); await p.wait_for_timeout(500)
            else: break
        print("filled",tot); await m.get_by_role("button",name="Mark form complete").click(); await p.wait_for_timeout(2500); print(await toasts(p))
    await p.reload(); await settle(p); print((await m.inner_text()).replace("\n"," | ")[120:700])
if __name__=="__main__": run(main)
