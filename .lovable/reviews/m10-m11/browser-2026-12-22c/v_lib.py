from n_lib import *
from api import rpc, show, token, _req
A=open('r_a5.txt').read().strip()
FILING="b750bb93-543a-4003-a0de-510a07ffd3f3"      # Sandy Point accepted return CV2-E06-2025-Q4
OTHER="ef6f3553-3396-46c8-b5c9-5d75306d8dd5"       # Windward accepted return
REF="Quarterly AML/CFT return, schedule 3 (transfers)"
async def sect(tp):
    x=await tp.aria_snapshot(); i=x.find('heading "Structured facts"'); j=x.find('heading "Working file completion"'); return x[i:j]
async def rec(page,tp,val,num,den,ref,ver,ev,note="Value taken from the institution's quarterly AML/CFT return."):
    fb=tp.get_by_role("button",name=re.compile("^(Update|Record)$")).first
    await expect(fb).to_be_visible(); await fb.click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    await d.locator("#fact-value").fill(val); await d.locator("#fact-num").fill(num); await d.locator("#fact-den").fill(den)
    await d.locator("#fact-ref").fill(ref); await d.locator("#fact-version").fill(ver)
    await d.locator("#fact-evidence").click(); lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
    opts=await lb.get_by_role("option").all_inner_texts()
    await lb.get_by_role("option").nth(1 if ev else 0).click(); await expect(lb).to_be_hidden()
    await d.locator("#fact-asof").fill("2027-12-31"); await d.locator("#fact-note").fill(note)
    async with page.expect_response(lambda r: "supervisory_assessment_fact_" in r.url and r.request.method=="POST") as ri:
        await d.get_by_role("button",name="Record fact").click()
    r=await ri.value; t=await r.text(); print(f"fact save val={val} ev={ev} ->",r.status,t[:230],"| evidence options:",opts)
    if r.status>=400:
        await expect(d.get_by_role("alert")).to_be_visible(); print("  shown on screen:",(await d.get_by_role("alert").inner_text())[:200]); await d.get_by_role("button",name="Close").first.click()
    await expect(d).to_be_hidden(timeout=20000)
    return r.status
async def scope(page):
    await page.get_by_role("tab",name="Question scope").click(); tp=page.get_by_role("tabpanel")
    await expect(tp.get_by_text("AML-TC-IR-01").first).to_be_visible()
    rows=[x.replace("\n"," ").replace("\t"," | ")[:230] for x in await tp.get_by_role("row").all_inner_texts() if "AML-TC" in x]
    tiles=(await tp.inner_text()).replace("\n"," | "); i=tiles.find("In methodology"); 
    await page.get_by_role("tab",name="Working file").click()
    return tiles[i:i+330], rows
async def ready(page):
    x=await page.locator("main").aria_snapshot(); i=x.find("Submission readiness"); j=x.find("tablist")
    sb=page.get_by_role("button",name="Submit for supervisory review"); return ("submit enabled: %s | "%(await sb.is_enabled()))+" ".join(l.strip() for l in x[i:j].split("\n") if "text:" in l)[:900]
