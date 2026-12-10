from lib import *
import re, subprocess, sys
sys.path.insert(0,'/tmp/ev39'); import api
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
async def toasts(page):
    return [t.strip() for t in await page.locator("[data-sonner-toast], [role=status] li, .swal2-popup").all_inner_texts() if t.strip()]
async def main(b):
    ctx,page=await login(b,'superadmin'); m=page.locator("main")
    n0=q("select count(*) from form_templates")
    try:
        # 1 save with nothing
        await page.goto(BASE+"/admin/forms/create?type=pre_license", wait_until="domcontentloaded")
        sv=m.get_by_role("button", name="Save Form")
        await expect(sv).to_be_visible()
        print("1 Save with nothing entered -> button disabled:", await sv.is_disabled())
        if await sv.is_enabled():
            await sv.click(); await page.wait_for_timeout(1500); print("   messages:", await toasts(page))
        # 2 name only, no sector / no section
        await m.get_by_placeholder("Enter form name").fill("Co-operative Annual Return Cover Sheet")
        if await sv.is_enabled():
            await sv.click(); await page.wait_for_timeout(1500); print("2 name only -> messages:", await toasts(page))
        else: print("2 name only -> Save disabled")
        # 3 sector + section but no fields
        await m.get_by_role("combobox").filter(has_text="Select sector").click()
        await page.get_by_role("option", name="Co-operative Financial Institutions", exact=True).click()
        await m.get_by_role("button", name="Add First Section").click()
        if await sv.is_enabled():
            await sv.click(); await page.wait_for_timeout(2000); print("3 empty section -> messages:", await toasts(page), "| url:", page.url.replace(BASE,"")[:60])
        else: print("3 empty section -> Save disabled")
        # 4 duplicate name of the published form
        await m.get_by_placeholder("Enter form name").fill("Co-operative Licence Application")
        await m.get_by_text("Text Input", exact=True).click()
        await m.get_by_text("Label", exact=True).locator("xpath=following::input[1]").fill("Registered name")
        if await sv.is_enabled():
            await sv.click(); await page.wait_for_timeout(2500); print("4 duplicate name -> messages:", await toasts(page), "| url:", page.url.replace(BASE,"")[:70])
        await page.screenshot(path="shots/fb1_dup.png")
        print("forms before/after:", n0, q("select count(*) from form_templates"), "| names:", q("select string_agg(name||'/'||status, '; ') from form_templates where created_at > now() - interval '5 minutes'"))
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
    # wrong actors, direct calls
    fid=q("select id from form_templates where name='Co-operative Licence Application' and status='published' limit 1")
    vid=q(f"select id from form_versions where template_id='{fid}' order by created_at desc limit 1") if q("select to_regclass('public.form_versions') is not null")=='t' else ''
    ffid=q(f"select id from form_fields where version_id='{vid}' limit 1") if vid else ''
    for who in [None,'regB','reviewer','approver','finance']:
        r=[]
        r.append(("rename", api.call(who,'PATCH',f'/rest/v1/form_templates?id=eq.{fid}',{"name":"Changed by refusal test"},prefer="return=representation")[:2]))
        r.append(("insert", api.call(who,'POST','/rest/v1/form_templates',{"name":"Refusal test form","form_type":"pre_license","status":"draft"},prefer="return=representation")[:2]))
        r.append(("delete", api.call(who,'DELETE',f'/rest/v1/form_templates?id=eq.{fid}',prefer="return=representation")[:2]))
        if ffid: r.append(("field", api.call(who,'PATCH',f'/rest/v1/form_fields?id=eq.{ffid}',{"label":"Changed"},prefer="return=representation")[:2]))
        print("NEG", who or "signed-out", [(a,s,b[:90]) for a,(s,b) in r])
    if ffid: print("NEG superadmin edits a field of the published version:", api.call('superadmin','PATCH',f'/rest/v1/form_fields?id=eq.{ffid}',{"label":"Changed"},prefer="return=representation"))
    print("unchanged:", q(f"select name||' / '||status from form_templates where id='{fid}'"), "| total forms:", q("select count(*) from form_templates"), "| field label:", q(f"select label from form_fields where id='{ffid}'") if ffid else "")
asyncio.run(run(main))
