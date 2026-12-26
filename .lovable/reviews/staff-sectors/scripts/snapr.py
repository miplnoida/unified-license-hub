"""snapr.py who route [n] [dialog-button]: accessibility outline after settling, optionally after pressing a button."""
from lib import *
from peek import settle
async def main(b):
    _,p=await login(b,sys.argv[1]); await p.goto(BASE+sys.argv[2]); await settle(p)
    if len(sys.argv)>4: await p.get_by_role("button",name=sys.argv[4]).first.click(); await p.wait_for_timeout(700)
    await snap(p,int(sys.argv[3]) if len(sys.argv)>3 else 3500)
if __name__=="__main__": run(main)
