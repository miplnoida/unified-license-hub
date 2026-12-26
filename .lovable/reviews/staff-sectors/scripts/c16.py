from e13 import *
C="41ca6d8e-ba24-439b-964c-6e42d695a214"
async def tab(p,t):
    await p.goto(BASE+"/complaints/"+C); await settle(p); await p.get_by_role("tab",name=t).click(); await settle(p)
async def main(b):
    _,p=await login(b,"m-complaints-sup"); await tab(p,"Current step"); print((await p.locator("main").inner_text()).replace("\n"," | ")[500:2300]); await ctl(p); await tab(p,"Case work"); print((await p.locator("main").inner_text()).replace("\n"," | ")[500:2000]); await ctl(p)
run(main)
