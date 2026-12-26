from cfg4 import *
from peek import settle
import api
def cnt(w,t,f=""):
    r=api.rest(w,"GET",f"/rest/v1/{t}?select=id{f}"); return len(r[1]) if r[0]==200 else r[0]
def fig(x,l):
    m=re.search(re.escape(l)+r"\n(\d+)",x); return m and int(m.group(1))
async def main(b):
    for w in ("A","sup","m-supervisor","other"):
        _,s=await login(b,w,True); n=s.locator("main"); await s.goto(BASE+"/dashboard"); await settle(s); x=await n.inner_text(); await shot(s,"T18-01-C-dashboard-"+w)
        fg={k:fig(x,k) for k in ("PENDING APPLICATIONS","Applications by status","Licences by status","Complaints","Within SLA\nClick to view","Breached\nClick to view","Total")}
        rows={"pending":cnt(w,"applications","&status=in.(submitted,in_progress)"),"applications":cnt(w,"applications","&status=neq.draft"),"licences":cnt(w,"licenses"),"complaints":cnt(w,"complaints"),"institutions":cnt(w,"licensees")}
        print("==",w,"figures",fg,"records this person can read",rows)
        await s.reload(); await settle(s); y=await n.inner_text(); print("same after reload:",{k:fig(y,k) for k in fg}==fg)
        for tile in ("PENDING APPLICATIONS","Breached","Licences by status","Complaints"):
            await s.goto(BASE+"/dashboard"); await settle(s); u=s.url
            try: await n.get_by_text(tile,exact=True).first.click(timeout=4000); await s.wait_for_function("u=>location.href!==u",arg=u,timeout=4000); await settle(s); t=await n.inner_text(); print("  open",tile,"->",s.url.replace(BASE,""),"| records:",sorted(set(re.findall(r"(?:APP|LIC|CMP|COM)-2026-\d+",t)))[:9],re.findall(r"\b\d+ (?:records|results|of \d+|applications|licences)\b",t)[:4])
            except Exception as e: print("  open",tile,"-> not a link")
        await s.goto(BASE+"/executive"); await settle(s); z=await n.inner_text(); print("  executive:",{k:fig(z,k) for k in ("OPEN APPLICATIONS","ACTIVE LICENCES","OPEN COMPLAINTS","OPEN ENFORCEMENT")}); await shot(s,"T18-01-C-executive-"+w)
        if w!="other" or 1:
            await s.goto(BASE+"/reports"); await settle(s); z=await n.inner_text(); print("  reports overview:",{k:fig(z,k) for k in ("Total Applications","Pending Applications","Active Licenses","Complaint Backlog")})
run(main)
