import sys; sys.path.insert(0,'/tmp/ss')
from lib import *
E["t1"]="two-regulators-201@qa.olras.invalid"; E["t2"]="one-regulator-202@qa.olras.invalid"
async def main(b):
    _,p=await login(b,"admin",True)
    # Aarti's step: Employee Management -> Edit profile -> Regulator
    await p.goto(BASE+"/admin/users"); await expect(p.get_by_role("heading",name="Employee Management").first).to_be_visible(); await ready(p)
    s=p.locator("main").get_by_placeholder(re.compile("search",re.I)).first; await s.fill("one-regulator-202")
    row=p.get_by_role("row").filter(has_text="one-regulator-202"); await expect(row).to_have_count(1)
    await row.get_by_role("button").last.click(); await p.get_by_role("menuitem",name="Edit profile").click()
    d=p.get_by_role("dialog"); await expect(d.get_by_text("Regulator",exact=True)).to_be_visible()
    await d.get_by_role("combobox").last.click(); await p.get_by_role("option",name="Saint Lucia Financial Services Regulatory Authority").click(); await shot(p,"assign-aarti-profile")
    await d.get_by_role("button",name="Save Changes").click(); await expect(d).to_have_count(0); await expect(row).to_contain_text("Saint Lucia"); print("PASS second officer's regulator saved")
    # Anisha's steps: Operating Structure -> People & Responsibilities -> Add responsibility -> A sector
    await p.goto(BASE+"/admin/operating-structure"); await p.get_by_role("tab",name="People & Responsibilities",exact=True).click()
    await p.get_by_placeholder("Search staff").fill("two-regulators-201"); await p.locator("main").get_by_role("button",name=re.compile("two-regulators-201")).click()
    for sec in ("International Banks","Credit Unions","Money Services Business"):
        await p.get_by_role("button",name="Add responsibility",exact=True).click(); await p.get_by_role("dialog").get_by_role("button",name=re.compile("^A sector")).click()
        d=p.get_by_role("dialog").filter(has_text="Responsibility for a sector"); await d.get_by_role("combobox").first.click(); await p.get_by_role("option",name=sec,exact=True).click()
        await d.get_by_text("Selected areas of work").click(); await d.get_by_text("Licensing & Authorisation",exact=True).click()
        if sec=="Credit Unions": await shot(p,"assign-anisha-sector")
        await d.get_by_role("button",name="Save",exact=True).click(); await expect(p.get_by_text(f"Responsibility recorded for {sec}").first).to_be_visible(); await expect(d).to_have_count(0); print("PASS saved",sec)
    await expect(p.locator("main").get_by_text("Money Services Business").first).to_be_visible(); await shot(p,"assign-anisha-result")
run(main)
