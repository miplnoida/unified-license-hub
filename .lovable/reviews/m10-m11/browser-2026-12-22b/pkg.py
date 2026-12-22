from lib import *
async def bind(page,typeLabel,match,why):
    row=page.get_by_role("row").filter(has_text=typeLabel).first
    await row.get_by_role("button",name=re.compile(r"^(Bind|Change)$")).click()
    await page.locator("#pp-component").click()
    lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
    print(" options for",typeLabel,":",await lb.get_by_role("option").all_inner_texts())
    await lb.get_by_role("option").filter(has_text=match).first.click()
    await page.locator("#pp-bind-rationale").fill(why)
    await page.get_by_role("button",name="Bind version").click()
    await expect(page.get_by_role("dialog")).to_be_hidden(timeout=20000)
    print(" bound",typeLabel,"->",(await row.inner_text()).replace("\n"," | ")[:200])
async def new_version(page,src,ver,why):
    await page.goto(BASE+"/admin/supervisory-policy-profiles/"+src,wait_until="domcontentloaded")
    await page.get_by_role("button",name="New Version").click()
    await page.locator("#pp-new-version").fill(ver)
    await page.locator("#pp-version-rationale").fill(why)
    await page.get_by_role("button",name="Create version").click()
    await expect(page).not_to_have_url(re.compile(src),timeout=30000)
    await expect(page).to_have_url(re.compile(r"policy-profiles/[0-9a-f-]{36}"))
    pid=page.url.split("/")[-1].split("?")[0]
    await page.get_by_role("tab",name="Components").click()
    return pid
async def submit(page):
    await page.get_by_role("button",name="Submit for Review").click()
    await page.locator("#pp-review-rationale").fill("Package version ready for independent approval.")
    await page.get_by_role("button",name="Submit for review").click()
    await expect(page.get_by_role("dialog")).to_be_hidden(timeout=20000)
async def approve_activate(page,pid):
    await page.goto(BASE+"/admin/supervisory-policy-profiles/"+pid,wait_until="domcontentloaded")
    await page.get_by_role("button",name="Approve Profile").click()
    await page.locator("#pp-approve-rationale").fill("Independently reviewed: bound components are approved versions and agree with each other.")
    await page.get_by_role("button",name="Record approval").click()
    await expect(page.get_by_role("dialog")).to_be_hidden(timeout=20000)
    await page.get_by_role("button",name="Activate").click()
    await page.locator("#pp-activate-rationale").fill("Activated as the package in force for FSRA AML/CFT assessments.")
    await page.get_by_role("button",name="Activate profile").click()
    await expect(page.get_by_role("dialog")).to_be_hidden(timeout=20000)
