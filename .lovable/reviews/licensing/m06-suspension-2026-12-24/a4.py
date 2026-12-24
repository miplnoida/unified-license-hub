from flow import *
async def go(b):
    ctx,page=await login(b,OFF,quiet=True)
    try:
        await open_lic(page)
        r=await api(page,"POST","/rest/v1/license_actions",{"license_id":"00000000-0000-0000-0000-000000000001","action_type":"suspend","actor_id":"f557d3f4-1cad-4050-872b-5fd9353739cb"}); print("direct history entry:",r[0],r[1][:120])
        await step(page,"Begin reinstatement review",{"Source / trigger":"entity request","Legal basis":LB},"The company filed the outstanding audited financial statements and asks for the licence to be reinstated.")
        await tryapi(page,"REINSTATE",{"legal_basis":LB,"effective_date":"2026-12-24"},R)
        await step(page,"Complete reinstatement verification",{"Legal basis":LB},"The audited financial statements were received and checked; the breach is remedied.")
        await tryapi(page,"REINSTATE",{"legal_basis":LB,"effective_date":"2027-01-15"},R)
    except Exception: await fail(page,S,"a4"); raise
    ctx,page=await login(b,SUP,quiet=True)
    try:
        await open_lic(page); await expect(page.get_by_text("This license is currently suspended.")).to_be_visible()
        await step(page,"Reinstate licence",{"Legal basis":LB,"Effective date":"2026-12-24"},"The breach is remedied and verified. The licence is reinstated.",shot="a4_decide")
        await expect(page.get_by_text("This license is currently suspended.")).to_have_count(0); print("suspended banner cleared without reload")
        await page.reload(wait_until="domcontentloaded"); await expect(page.get_by_text("Reinstate").first).to_be_visible(timeout=40000)
        await page.screenshot(path=str(S/"a4_active.png")); m=page.get_by_test_id("license-adverse-matter")
        await expect(m.first).to_be_visible()
        for i in range(3): await m.nth(i).screenshot(path=str(S/f"a4_matter{i}.png"))
        print(re.sub(r"\s+"," ",await m.nth(0).inner_text())[:900]); print(re.sub(r"\s+"," ",await m.nth(2).inner_text())[:1500])
        print((await api(page,"GET",f"/rest/v1/licenses?id=eq.{L}&select=status,pending_status,pending_status_effective_date"))[1])
        await tryapi(page,"REINSTATE",{"legal_basis":LB,"effective_date":"2026-12-24"},R)
    except Exception: await fail(page,S,"a4s"); raise
asyncio.run(run(go))
