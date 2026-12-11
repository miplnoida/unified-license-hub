import asyncio, hashlib, re
from pathlib import Path
from playwright.async_api import async_playwright, expect

HERE = Path(__file__).parent
FILES = HERE / "files"
SHOTS = HERE / "screenshots"; SHOTS.mkdir(exist_ok=True)
expect.set_options(timeout=20_000)
V = "dc4529f6"
OFFICE = ['macro.xlsm', 'binary.XLSB', 'Board Minutes.DOCX', 'legacy.doc', 'macro.docm', 'budget.xlsx', 'legacy.xls']
OTHER = {'Licence Certificate.PDF': 'pdf', 'site-photo.JPG': 'image', 'seal.png': 'image', 'scan.webp': 'image', 'stamp.gif': 'image', 'notes.txt': 'text', 'ledger.CSV': 'text'}

def sha(b): return hashlib.sha256(b).hexdigest()

async def save(page, trigger, name):
    async with page.expect_download() as info:
        await trigger()
    d = await info.value
    assert d.suggested_filename == name, (d.suggested_filename, name)
    p = HERE / "downloads" / name
    await d.save_as(p)
    assert sha(p.read_bytes()) == sha((FILES / name).read_bytes()), f"bytes differ for {name}"

RENDER = '''async ({v, names}) => {
              const React = await import(`/@oj-deps/react__oj_named.mjs?v=${v}`);
              const { createRoot } = await import(`/@oj-deps/react-dom_client__oj_named.mjs?v=${v}`);
              const { FileReviewActions } = await import('/src/components/shared/FileReviewActions.tsx');
              const { AttachmentDisplay } = await import('/src/components/registration/AttachmentDisplay.tsx');
              document.body.innerHTML = '<div id="harness" style="padding:24px;max-width:760px"></div>';
              const h = React.createElement;
              const url = (n) => `/__review_files/${encodeURIComponent(n)}`;
              createRoot(document.getElementById('harness')).render(h('div', null,
                h('h2', null, 'Shared control (older upload: no type metadata)'),
                h('div', { 'data-testid': 'shared' }, names.map(n => h('div', { key: n, 'data-file': n, style: { padding: '6px 0' } },
                  h(FileReviewActions, { file: { name: n, type: null }, load: () => fetch(url(n)).then(r => r.blob()) })))),
                h('h2', null, 'Submitted answers view (read-only attachment rows)'),
                h('div', { 'data-testid': 'submitted' }, names.map(n => h('div', { key: n, 'data-file': n, style: { padding: '4px 0' } },
                  h(AttachmentDisplay, { value: { name: n, url: url(n), type: 'application/octet-stream' } })))),
              ));
            }'''

async def main():
    async with async_playwright() as pw:
        browser = await pw.chromium.launch(headless=True)
        context = await browser.new_context(viewport={"width": 1280, "height": 1800}, accept_downloads=True)
        async def serve(route):
            from urllib.parse import unquote
            name = unquote(route.request.url.split('/__review_files/')[1])
            await route.fulfill(body=(FILES / name).read_bytes(), content_type="application/octet-stream")
        await context.route("**/__review_files/*", serve)
        ALL = OFFICE + list(OTHER)
        chunks = [(area, ALL[i:i+4]) for area in ("shared", "submitted") for i in range(0, len(ALL), 4)]
        page = None
        try:
            for area, names in chunks:
                # A fresh page per few files: Chromium asks before a page saves many files in a row.
                page = await context.new_page()
                page.on("pageerror", lambda e: print("PAGEERROR:", e))
                await page.goto("http://localhost:8080/login", wait_until="domcontentloaded")
                await expect(page.get_by_role("button", name=re.compile("sign in", re.I)).first).to_be_visible()
                await page.evaluate(RENDER, {"v": V, "names": names})
                box = page.get_by_test_id(area)
                for name in names:
                    row = box.locator(f'[data-file="{name}"]')
                    if name in OFFICE:
                        await expect(row.get_by_text("Download to review this file.")).to_be_visible()
                        await expect(row.get_by_role("button", name=f"Preview {name}", exact=True)).to_have_count(0)
                        await save(page, lambda: row.get_by_role("button", name=f"Download file {name}", exact=True).click(), name)
                        await save(page, lambda: row.get_by_role("button", name=f"Download {name}", exact=True).click(), name)
                        await expect(page.get_by_role("dialog")).to_have_count(0)
                        print(f"ok [{area}] {name}: no preview, note shown, name + icon download original")
                        continue
                    kind = OTHER[name]
                    await expect(row.get_by_text("Download to review this file.")).to_have_count(0)
                    for opener in (f"Preview {name}", f"Open preview of {name}"):
                        await row.get_by_role("button", name=opener, exact=True).click()
                        dialog = page.get_by_role("dialog")
                        await expect(dialog).to_be_visible()
                        if kind == 'image':
                            await expect(dialog.get_by_role("img", name=name)).to_be_visible()
                            await page.wait_for_function("n => { const i=[...document.querySelectorAll('[role=dialog] img')].find(x=>x.alt===n); return i && i.complete && i.naturalWidth===320 }", arg=name)
                        elif kind == 'pdf':
                            await expect(dialog.locator("canvas")).to_be_visible()
                            await expect(dialog.get_by_text("Unable to preview this PDF")).to_have_count(0)
                            await expect(dialog.get_by_text("Loading PDF")).to_have_count(0)
                            await page.wait_for_function("() => { const c=document.querySelector('[role=dialog] canvas'); if (!c || c.width<100) return false; const d=c.getContext('2d').getImageData(0,0,c.width,c.height).data; let dark=0; for (let i=0;i<d.length;i+=4) if (d[i+3]>0 && d[i]<120 && d[i+1]<120 && d[i+2]<120) dark++; return dark>50; }")
                        else:
                            await expect(dialog.get_by_test_id("file-text-preview")).to_contain_text((FILES / name).read_text().splitlines()[1])
                        if opener.startswith("Preview"):
                            await dialog.screenshot(path=SHOTS / f"{area}-{name}.png")
                            await save(page, lambda: dialog.get_by_role("button", name="Download file").click(), name)
                        await page.keyboard.press("Escape")
                        await expect(page.get_by_role("dialog")).to_have_count(0)
                    await save(page, lambda: row.get_by_role("button", name=f"Download {name}", exact=True).click(), name)
                    print(f"ok [{area}] {name}: preview via icon + name ({kind}), download from row and preview")
                await box.screenshot(path=SHOTS / f"{area}-{names[0]}-list.png")
                await page.close()
        except Exception:
            print("URL:", page.url)
            print((await page.locator("body").aria_snapshot())[:3000])
            await page.screenshot(path=HERE / "failure.png")
            raise
        finally:
            await browser.close()
asyncio.run(main())
