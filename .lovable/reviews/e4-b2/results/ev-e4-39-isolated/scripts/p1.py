from lib import *
import re, time
APP=os.environ.get("APP","1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"); WHO=os.environ.get("WHO","regB"); STAGE=os.environ.get("STAGE","toreview")
T0=time.time()
def trace(page, log):
    def onreq(r):
        if "application_draft_save" in r.url:
            d=(r.post_data_json or {}).get("_data",{})
            r._n=len(log)+1
            log.append(f"  save#{r._n} SENT  t={time.time()-T0:6.2f}s step={d.get('wizard_step')} review_confirmed_at={d.get('review_confirmed_at')} reconfirm={d.get('review_reconfirm_required')}")
        elif "/applications?" in r.url and r.method=="GET" and "select=data" in r.url:
            log.append(f"  read        t={time.time()-T0:6.2f}s")
    def onresp(r):
        if "application_draft_save" in r.url:
            log.append(f"  save#{getattr(r.request,'_n','?')} DONE  t={time.time()-T0:6.2f}s status={r.status}")
    page.on("request", onreq); page.on("response", onresp)
def db():
    import subprocess
    return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",f"select 'stored: step='||coalesce(data->>'wizard_step','-')||' review_confirmed_at='||coalesce(data->>'review_confirmed_at','NULL')||' reconfirm='||coalesce(data->>'review_reconfirm_required','-')||' status='||status from applications where id='{APP}'"],capture_output=True,text=True).stdout.strip()
async def resume(page):
    m=page.locator("main")
    await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
    await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
    await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
    return m
async def review_state(page, tag):
    m=page.locator("main")
    if "step=documents" in page.url or "step=forms" in page.url:
        if "step=forms" in page.url:
            await m.get_by_role("button", name="Continue").last.click()
            await page.wait_for_function("() => /step=(documents|review)/.test(location.href)", timeout=15000)
        if "step=documents" in page.url: await m.get_by_role("button", name="Continue to Review").click()
    elif "step=review" not in page.url:
        g4=m.get_by_role("button", name=re.compile("Go to step 4"))
        await expect(m.get_by_role("button", name="Back to Review")).to_be_visible(timeout=30000)
        if await g4.is_disabled(): await m.get_by_role("button", name="Back to Review").click()
        else: await g4.click()
    await page.wait_for_function("() => /step=review/.test(location.href)", timeout=15000)
    cb=m.get_by_role("checkbox", name=re.compile("^I have reviewed all the information"))
    await expect(cb).to_be_visible()
    fwd=[x.strip().replace("\n"," ") for x in await m.get_by_role("button").all_inner_texts() if re.search("Confirm|Continue|Proceed|Submit", x)]
    note=[n.strip()[:70] for n in await m.get_by_text(re.compile("already accepted", re.I)).all_inner_texts()][:1]
    print(f"[{tag}] ticked={await cb.is_checked()} forward={fwd} note={note} | {db()}")
    await page.screenshot(path=f"shots/p1_{WHO}_{tag}.png")
    return cb
async def main(b):
    ctx,page=await login(b, WHO, fresh=(STAGE=="fresh")); page.set_default_timeout(15000)
    errs=[]; page.on("pageerror", lambda e: errs.append(str(e)[:200]))
    try:
        m=await resume(page)
        print("resumed at:", page.url.split("step=")[-1][:12], "|", db())
        if STAGE=="look":
            await snap(page, 3000); return
        if STAGE=="accept":
            n=int(os.environ.get("N","1"))
            for i in range(n):
                cb=await review_state(page, f"round{i+1}_before")
                log=[]; trace(page, log) if i==0 else None
                if i==0: page._log=log
                page._log.clear()
                if not await cb.is_checked():
                    await cb.check(); await m.get_by_role("button", name="Confirm & Proceed").click()
                else:
                    await m.get_by_role("button", name=re.compile("Continue to")).click()
                await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
                await expect(m.get_by_role("heading", name=re.compile("Application Payment|Submit Application"))).to_be_visible(timeout=30000)
                await page.wait_for_timeout(2500)
                print(f"round {i+1}: left Review -> payment. Draft saves in order:"); print("\n".join(page._log)); print("  ", db())
                m=await resume(page)
        if STAGE=="change":
            await m.get_by_role("button", name=re.compile("Go to step 2")).click()
            await page.wait_for_function("() => /step=forms/.test(location.href)", timeout=15000)
            await m.get_by_role("button", name=re.compile("^(Start|Continue|Edit|Resume|View)")).first.click()
            fld=m.get_by_text("Registered name of the co-operative").first.locator("xpath=following::input[1]")
            await expect(fld).to_be_visible()
            old=await fld.input_value(); new=os.environ.get("NEWNAME") or (old[:-5] if old.endswith(" Ltd.") else old+".")
            await fld.fill(new)
            await m.get_by_role("button", name="Submit", exact=True).click()
            await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
            await page.wait_for_timeout(1500)
            print(f"answer changed: {old!r} -> {new!r} |", db())
        if STAGE=="paypage":
            if "step=payment" not in page.url:
                await m.get_by_role("button", name=re.compile("Go to step 5")).click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
            await expect(m.get_by_role("heading", name=re.compile("Application Payment|Submit Application"))).to_be_visible(timeout=30000)
            await expect(m.get_by_text(re.compile("awaiting Finance verification", re.I)).first).to_be_visible(timeout=30000)
            hs=[h.strip() for h in await m.get_by_role("heading").all_inner_texts()]
            bs=[x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search("Submit|Confirm|Pay |Withdraw|Back", x)]
            print(f"[{os.environ.get('TAG','paypage')}] headings={hs[1:]} buttons={bs} submit_enabled={[await x.is_enabled() for x in await m.get_by_role('button', name='Submit Application').all()]} |", db())
            await page.screenshot(path=f"shots/p1_{WHO}_{os.environ.get('TAG','paypage')}.png")
        if STAGE in("check","fresh"):
            await review_state(page, os.environ.get("TAG",STAGE))
        print("page errors:", errs)
    except Exception:
        print("FAILED at", page.url); await snap(page, 1500); await page.screenshot(path="shots/failure.png"); import traceback; print("ERR:", traceback.format_exc().splitlines()[-1][:300]); sys.exit(1)
asyncio.run(run(main))
