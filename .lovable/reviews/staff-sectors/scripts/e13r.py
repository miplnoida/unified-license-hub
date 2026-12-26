from e13 import *
X=open("/tmp/ss/exam_url").read(); F=open("/tmp/ss/finding_url").read()
async def main(b):
    for w in():
        _,s=await login(b,w,True); await show(s,X,"Team",700); await show(s,X,"Data requests",900); await show(s,X,"Workpapers",300); await shot(s,"T13-02-C-"+w)
        await s.goto(BASE+"/supervision/examinations"); await settle(s); r=s.locator("tr",has_text="EXM-2026-00002"); print("register row:",(await r.first.inner_text()).replace("\n"," | ") if await r.count() else "none")
    _,x=await login(b,"m-examiner",True); p=await show(x,X,"Data requests",0); await p.get_by_role("button",name=re.compile("^All")).click(); d=p.get_by_test_id("response-documents"); print("lead now sees:",await d.first.inner_text())
    async with x.expect_popup() as pop: await d.first.get_by_role("button").first.click()
    print("document opened:",(await pop.value).url.split("?")[0][-40:]); await shot(x,"T13-02-C-document")
    await x.goto(BASE+"/my-work"); await settle(x); print("my work:",(await x.locator("main").inner_text()).replace("\n"," | ")[:1200]); await shot(x,"T13-02-A-mywork")
    _,o=await login(b,"m-outofscope"); await o.goto(BASE+X); await settle(o); print("other regulator:",(await o.locator("main").inner_text()).replace("\n"," | ")[:300]); await shot(o,"T13-02-B-other")
run(main)
