import sys,re,json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
S=Path(__file__).parent/"screenshots"; L="b69c4767-20c8-4d19-b314-e4e324ab3c81"
OFF="licensing_officer"; SUP="licensing_supervisor"; PRI="qa-e3-primary@qa.olras.invalid"
async def open_lic(page):
    await page.goto(BASE+f"/licenses/{L}",wait_until="domcontentloaded")
    await expect(page.get_by_text("LIC-2026-000168").first).to_be_visible(timeout=40000)
async def pick(page,scope,label,option):
    await scope.click(); await page.get_by_role("option",name=option).first.click()
async def step(page,label,fields=None,reason=None,submit=True,shot=None,expect_disabled=False):
    box=page.get_by_test_id("license-current-step-actions"); await expect(box).to_be_visible(timeout=40000)
    await box.get_by_role("combobox").first.click()
    await page.get_by_role("option",name=re.compile("^"+re.escape(label))).first.click()
    req=page.get_by_test_id("license-step-input-requirements")
    if fields: await expect(req).to_be_visible(timeout=20000)
    for lab,val in (fields or {}).items():
        cell=req.locator("> div").filter(has=page.locator("label",has_text=re.compile("^"+re.escape(lab))))
        cb=cell.get_by_role("combobox")
        if await cb.count(): await cb.click(); await page.get_by_role("option",name=val,exact=True).click()
        else: await cell.locator("input,textarea").fill(val)
    if reason is not None: await box.get_by_placeholder(re.compile("^Rationale")).fill(reason)
    btn=box.get_by_role("button",name=re.compile("^"+re.escape(label)))
    if shot: await page.screenshot(path=str(S/f"{shot}.png"))
    if expect_disabled:
        await expect(btn).to_be_disabled(); print("  refused on screen:",label,"|",(await box.locator(".text-destructive, span.text-xs").all_inner_texts())); return
    if not submit: return
    await expect(btn).to_be_enabled()
    async with page.expect_response(lambda r:"rpc/license_lifecycle_step" in r.url and r.request.method=="POST",timeout=40000) as ri: await btn.click()
    r=await ri.value; body=await r.text(); print("STEP",label,r.status,"" if r.status<400 else body[:300])
    if r.status>=400: raise Exception(body[:300])
    await expect(page.get_by_text("Lifecycle action recorded",exact=True).first).to_be_visible()
    return json.loads(body)
async def tryapi(page,key,payload=None,reason=None,lic=L):
    r=await rpc(page,"license_lifecycle_step",{"_license_id":lic,"_action_key":key,"_payload":payload or {},"_reason":reason})
    b=r[1]
    try: j=json.loads(b); b=(j.get("message","")+" | "+str(j.get("details") or "")) if r[0]>=400 else "ACCEPTED"
    except Exception: pass
    print("  API",key,"->",r[0],b[:260]); return r
R="Reason long enough for a refusal check."
LB="Licensing Act, suspension of licence for breach"
async def fn(page,name,body):
    import requests
    tok=await page.evaluate("()=>JSON.parse(localStorage.getItem(Object.keys(localStorage).find(x=>x.endsWith('-auth-token')))).access_token")
    r=requests.post("https://sndfttzqmbkmkcnrvpfn.supabase.co/functions/v1/"+name,json=body,headers={"apikey":"sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg","Authorization":"Bearer "+tok,"Origin":"http://localhost:8080"},timeout=40)
    return r.status_code,r.text[:400]
