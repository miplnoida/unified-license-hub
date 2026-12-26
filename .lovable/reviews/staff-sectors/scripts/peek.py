"""peek.py who route [route...] - sign in and print what the page says."""
from lib import *
async def settle(p):
    await p.evaluate("()=>{window.__t=null;window.__s=Date.now()}")
    try: await p.wait_for_function("()=>{const m=document.querySelector('main')||document.body;const t=m.innerText;if(t!==window.__t||/Loading|Restoring/.test(t)||m.querySelector('.animate-pulse,.animate-spin')){window.__t=t;window.__s=Date.now()}return t.length>25&&Date.now()-window.__s>1800}",timeout=30000)
    except Exception: print("still busy after 30s")
async def main(b):
    who=sys.argv[1]; _,p=await login(b,who, "fresh" in sys.argv)
    for r in [x for x in sys.argv[2:] if x!="fresh"]:
        await p.goto(BASE+r); 
        await settle(p)
        t=re.sub(r"\n\s*\n+","\n",await p.locator("main").first.inner_text() if await p.locator("main").count() else await p.locator("body").inner_text())
        n=re.sub("[^a-z0-9]+","-",(who+r).lower())[:70]; await shot(p,"peek-"+n); print(f"=== {who} {r} -> {p.url.replace(BASE,'')}\n"+t[:int(os.environ.get('N','1500'))])
if __name__=="__main__": run(main)
