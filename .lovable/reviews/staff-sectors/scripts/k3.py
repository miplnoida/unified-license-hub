from o1 import *
async def main(b):
    c,p=await login(b,"A"); await act(p,4,"Approve","Corrected name and articles checked against the certificate of incorporation. Recommended for decision.","T04-04-A-officer-approved")
    c,p=await login(b,"app"); await opena(p,4); print(clean(await p.locator("main").aria_snapshot())[1200:3000]); await act(p,4,"Approve","Decision attempted before Finance verification.","T04-04-B-refused-before-finance")
    print(sql(f"select count(*) from licenses where application_id='{APP[4]}'"))
run(main)
