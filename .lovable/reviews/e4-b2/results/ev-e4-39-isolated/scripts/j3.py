from lib import *
import re
WHO=os.environ.get("WHO","regA"); APP=os.environ.get("APP","4411fd39-0086-49c1-957c-07e9cf160364"); PATHS=os.environ.get("PATHS","/applications/{id}/continue").split(",")
async def main(b):
    ctx,page=await login(b, WHO)
    try:
        for p in PATHS:
            await page.goto(BASE+p.format(id=APP), wait_until="domcontentloaded")
            await expect(page.locator("main").first).to_be_visible()
            try: await page.wait_for_function("() => !document.body.innerText.includes('Loading') && document.querySelector('main h1, main h2, main h3')", timeout=15000)
            except Exception: pass
            try: await expect(page.get_by_text("Restoring your draft...")).to_have_count(0, timeout=15000)
            except Exception: print("  still restoring after 15s")
            print("=====", WHO, p, "->", page.url.replace(BASE,""))
            s=await page.locator("main").aria_snapshot()
            s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "listitem" not in l and "link \"" not in l)
            print(s[:int(os.environ.get("N","3500"))])
            toasts=await page.locator("[data-sonner-toast]").all_inner_texts()
            if toasts: print("TOASTS:", toasts)
            await page.screenshot(path=f"shots/j3_{WHO}_{p.strip('/').replace('/','_').replace('{id}','app')}.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); raise
asyncio.run(run(main))
