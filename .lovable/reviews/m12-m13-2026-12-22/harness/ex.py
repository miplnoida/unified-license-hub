import asyncio,sys,re,json
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
EW=open('/tmp/browser/m1213/exam_w.txt').read().strip().split("?")[0]; EM=open('/tmp/browser/m1213/exam_m.txt').read().strip().split("?")[0]
async def tst(page,want=None):
    t=page.locator("[data-sonner-toast]")
    t=t.filter(has_text=re.compile(want)) if want else t
    t=t.last; await expect(t).to_be_visible(); s=(await t.inner_text()).replace("\n"," "); print("  toast:",s); return s
def setexam(k):
    global EW
    EW=open(f'/tmp/browser/m1213/{k}.txt').read().strip().split("?")[0]; return EW
async def show(page,url,tab="Current step",n=1500,full=True):
    await page.goto(BASE+url,wait_until="domcontentloaded")
    await expect(page.get_by_role("tab",name="Current step")).to_be_visible()
    if full and await page.get_by_role("button",name="View full examination workspace").count(): await page.get_by_role("button",name="View full examination workspace").click()
    await page.get_by_role("tab",name=tab,exact=True).click()
    p=page.get_by_role("tabpanel",name=tab,exact=True); await expect(p).to_be_visible()
    await expect(p.locator(".animate-spin")).to_have_count(0)
    txt=(await p.inner_text()).replace("\n"," | ")
    print(f"[{tab}] {txt[:n]}")
    print("   buttons:",[x for x in await p.get_by_role("button").all_inner_texts() if x.strip()])
    return p
async def stage(page): 
    m=re.search(r"Stage: ([A-Za-z ]+)",await page.locator("main").inner_text()); return m.group(1) if m else "?"
