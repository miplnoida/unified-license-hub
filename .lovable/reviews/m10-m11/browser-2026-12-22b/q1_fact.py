from n_lib import *
A=open('r_a3.txt').read().strip()
async def sect(tp):
    x=await tp.aria_snapshot(); i=x.find('heading "Structured facts"'); j=x.find('heading "Working file completion"'); return x[i:j]
async def rec(page,tp,btn,val,num,den,src,ref,asat,note,expect_ok=True):
    await tp.get_by_role("button",name=btn,exact=True).click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    await d.get_by_role("textbox",name="Value (%)").fill(val)
    await d.get_by_role("textbox",name=re.compile("^Numerator")).fill(num); await d.get_by_role("textbox",name=re.compile("^Denominator")).fill(den)
    await d.get_by_role("textbox",name="Where the value comes from").fill(src)
    await d.get_by_role("textbox",name="Source reference").fill(ref)
    await d.get_by_role("textbox",name="As at").fill(asat); await d.get_by_role("textbox",name="Note").fill(note)
    async with page.expect_response(lambda r: "supervisory_assessment_fact_" in r.url and r.request.method=="POST") as ri:
        await d.get_by_role("button",name="Record fact").click()
    r=await ri.value; t=await r.text(); print("fact save",r.url.split("/")[-1],r.status,t[:400])
    if r.status>=400 or '"error"' in t[:60]:
        print("dialog after refusal:",(await d.inner_text())[-300:].replace("\n"," | ")); await d.get_by_role("button",name="Close").click()
    await expect(d).to_be_hidden(timeout=20000)
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        await rec(page,tp,"Record","8","80","1000","RETURN","","2026-12-31","Attempt without a source reference.")
        print("AFTER NO-REFERENCE ATTEMPT\n",(await sect(tp))[:1500])
    except Exception: await fail(page,"q1"); raise
if __name__=="__main__": asyncio.run(run(main))
