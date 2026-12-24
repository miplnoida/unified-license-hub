from flow import *
async def go(b):
    ctx,page=await login(b,SUP,quiet=True)
    try:
        await open_lic(page); await expect(page.get_by_text("active → suspended from 2026-12-29").first).to_be_visible(timeout=30000); print("history shows planned date")
        await expect(page.get_by_text("suspended → active").first).to_be_visible()
        f=page.get_by_role("button",name="QA-response.pdf").first; await f.scroll_into_view_if_needed(); await page.screenshot(path=str(S/"a5_history.png"))
        async with page.expect_download(timeout=30000) as d: await f.click()
        x=await d.value; print("downloaded",x.suggested_filename,(await x.path()).stat().st_size)
        r=await rpc(page,"license_register_page",{"_search":"LIC-2026-000168","_status":None,"_sector_id":None,"_sla_state":None,"_page":0,"_page_size":5,"_sort_by":"valid_until","_sort_dir":"asc"}); print("register",[(x["license_number"],x["status"]) for x in json.loads(r[1])])
    except Exception: await fail(page,S,"a5"); raise
    ctx,page=await login(b,PRI,quiet=True)
    try:
        r=await api(page,"GET","/rest/v1/notifications?select=title,created_at&order=created_at.desc&limit=3"); print(r[1])
        r=await rpc(page,"file_upload_release_state",{"_file_upload_id":"e40b9547-4bd4-4dbc-bb47-0fde46e38a51","_file_path":None}); print("company on response file record",r[0],r[1][:200])
        r=await api(page,"GET","/rest/v1/file_uploads?id=eq.e40b9547-4bd4-4dbc-bb47-0fde46e38a51&select=id"); print(r)
    except Exception: await fail(page,S,"a5c"); raise
    p=await (await b.new_context(viewport={"width":1280,"height":1200})).new_page()
    await p.goto(BASE+f"/registry/licensees/{L}",wait_until="domcontentloaded"); await expect(p.get_by_text("QA-E3 Registration Applicant Limited").first).to_be_visible(timeout=30000); print("public page shows the licence again; mentions suspension:",await p.get_by_text(re.compile("suspen",re.I)).count()); await p.screenshot(path=str(S/"a5_public.png"))
asyncio.run(run(go))
