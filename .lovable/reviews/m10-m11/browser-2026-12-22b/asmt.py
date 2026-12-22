from lib import *
ENT="Sandy Point Merchant Bank"
async def open_pick(page,ent=ENT):
    await page.goto(BASE+"/supervision/aml/assessments",wait_until="domcontentloaded")
    await page.get_by_role("button",name=re.compile(r"New AML.CFT assessment",re.I)).first.click()
    await page.locator("#aml-entity-pick").click()
    await page.get_by_role("option",name=re.compile(ent)).first.click()
async def create(page,ent=ENT,pfrom="2026-01-01",pto="2026-06-30",note="Periodic AML/CFT risk assessment for the 2027 supervisory cycle."):
    await open_pick(page,ent)
    await page.locator("#aml-programme-pick").click()
    await page.get_by_role("option").filter(has_text=re.compile("periodic",re.I)).first.click()
    ok=page.get_by_test_id("aml-policy-basis-ok"); await expect(ok).to_be_visible()
    print("BASIS OK:",await ok.inner_text())
    await page.get_by_role("button",name="Continue").click()
    d=page.get_by_role("dialog")
    await expect(d.get_by_role("button",name="Create assessment")).to_be_visible()
    await d.get_by_role("textbox",name=re.compile("Review period from")).fill(pfrom)
    await d.get_by_role("textbox",name=re.compile("Review period to")).fill(pto)
    for ta in await d.locator("textarea").all(): await ta.fill(note)
    await d.get_by_role("button",name="Create assessment").click()
    await expect(page).to_have_url(re.compile(r"/supervision/aml/assessments/[0-9a-f-]{36}"),timeout=45000)
    return page.url.split("/")[-1].split("?")[0]
