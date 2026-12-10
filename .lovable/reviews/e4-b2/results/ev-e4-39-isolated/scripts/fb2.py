from lib import *
import re, subprocess, sys
sys.path.insert(0,'/tmp/ev39'); import api
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
NAME="Co-operative Annual Return Cover Sheet"
async def main(b):
    ctx,page=await login(b,'superadmin'); m=page.locator("main")
    try:
        await page.goto(BASE+"/admin/forms?tab=pre_license", wait_until="domcontentloaded")
        await m.get_by_placeholder("Search by form name...").fill(NAME)
        row=m.get_by_role("row").filter(has_text=NAME)
        await expect(row).to_have_count(1)
        cb=row.get_by_role("combobox")
        print("status control:", await cb.count(), (await cb.inner_text()) if await cb.count() else "")
        await cb.click(); await page.get_by_role("option", name="Published", exact=True).click()
        for _ in range(3):
            await page.wait_for_timeout(1500)
            sw=page.locator(".swal2-popup"); dl=page.locator("[role=dialog],[role=alertdialog]")
            if await sw.count():
                print("SWAL:", " ".join((await sw.inner_text()).split())[:300])
                if await page.locator(".swal2-confirm").count(): await page.locator(".swal2-confirm").click()
                continue
            if await dl.count():
                print("DLG:", " ".join((await dl.first.inner_text()).split())[:400])
                btn=dl.first.get_by_role("button").filter(has_text=re.compile("Publish|Confirm|Yes"))
                if await btn.count() and await btn.last.is_enabled(): await btn.last.click()
                else: print("  publish button unavailable"); await page.keyboard.press("Escape")
                continue
            break
        print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
        print("1 publish an empty form -> stored:", q(f"select status from form_templates where name='{NAME}'"))
        await page.screenshot(path="shots/fb2_publish_empty.png")
        if q(f"select status from form_templates where name='{NAME}'")!='published':
            await page.reload(wait_until="domcontentloaded")
            await m.get_by_placeholder("Search by form name...").fill(NAME)
            row=m.get_by_role("row").filter(has_text=NAME)
            await row.get_by_role("button", name="Row actions").click()
            print("row actions:", await page.get_by_role("menuitem").all_inner_texts())
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
    fid=q("select id from form_templates where name='Co-operative Licence Application' and status='published' limit 1")
    ffid=q(f"select f.id from form_fields f join form_versions v on v.id=f.version_id where v.template_id='{fid}' limit 1")
    for who in [None,'regB','reviewer','approver','finance']:
        r=[("rename", api.call(who,'PATCH',f'/rest/v1/form_templates?id=eq.{fid}',{"name":"Changed by refusal test"},prefer="return=representation")),
           ("insert", api.call(who,'POST','/rest/v1/form_templates',{"name":"Refusal test form","form_type":"pre_license","status":"draft"},prefer="return=representation")),
           ("delete", api.call(who,'DELETE',f'/rest/v1/form_templates?id=eq.{fid}',prefer="return=representation")),
           ("field", api.call(who,'PATCH',f'/rest/v1/form_fields?id=eq.{ffid}',{"label":"Changed"},prefer="return=representation"))]
        print("NEG", who or "signed-out", [(a,s,bb[:70]) for a,(s,bb) in r])
    print("NEG superadmin edits a field of the published version:", api.call('superadmin','PATCH',f'/rest/v1/form_fields?id=eq.{ffid}',{"label":"Changed"},prefer="return=representation"))
    print("unchanged:", q(f"select name||' / '||status from form_templates where id='{fid}'"), "| forms:", q("select count(*) from form_templates"), "| field:", q(f"select label from form_fields where id='{ffid}'"))
asyncio.run(run(main))
