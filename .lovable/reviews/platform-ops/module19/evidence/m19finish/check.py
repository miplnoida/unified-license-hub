import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
async def main(b):
 ctx,page=await login(b,'licensing_supervisor',quiet=True)
 for path in ['/dashboard','/settings/integrations']:
  for rep in range(3):
   await page.goto(BASE+path,wait_until='domcontentloaded')
   await expect(page.locator('main h1, main h2').first).to_be_visible(timeout=30000)
   await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')",timeout=30000)
   entries=await page.evaluate("""()=>performance.getEntriesByType('resource').filter(e=>e.name.includes('/rest/v1/')).map(e=>({name:e.name.split('/rest/v1/')[1],duration:Math.round(e.duration)})).sort((a,b)=>b.duration-a.duration)""")
   print(path,'run',rep,'top',json.dumps(entries[:16]))
   await page.evaluate('()=>performance.clearResourceTimings()')
 await ctx.close()
if __name__=='__main__': asyncio.run(run(main))
