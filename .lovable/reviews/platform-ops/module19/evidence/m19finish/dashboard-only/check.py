import sys,asyncio,json,os,time,threading,statistics,random; sys.path.insert(0,'/tmp/browser/lib')
from h import *
import requests
from pathlib import Path
OUT=Path(__file__).parent
SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
SCREENS=["/dashboard"]
ACCTS=["licensing_supervisor","prudential_analyst","prudential_supervisor","inspector","returns_officer","returns_supervisor","complaints_officer","conduct_analyst","auditor","system_administrator"]
WRITEY=re.compile(r"(set|mark|log|record|update|insert|create|touch|ack|save|submit|delete|assign|kick|run|claim|consume|issue|send|dispatch)",re.I)
def tokens():
    out=[]
    for a in ACCTS:
        for _ in range(2):
            r=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":a+"@mishainfotech.com","password":os.environ["CERT_V2_DEFAULT_PASSWORD"]},timeout=30)
            if r.status_code==200: out.append(r.json()["access_token"])
            else: print("login failed",a,r.status_code)
    return out
async def settle(page):
    await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
    await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')",timeout=30000)
async def timed(page,path):
    t=time.time(); await page.goto(BASE+path,wait_until="domcontentloaded"); await settle(page); elapsed=time.time()-t
    entries=await page.evaluate("""()=>performance.getEntriesByType('resource').filter(e=>e.name.includes('/rest/v1/')).map(e=>({name:e.name.split('/rest/v1/')[1],duration:Math.round(e.duration)})).sort((a,b)=>b.duration-a.duration)""")
    print('PAGE',path,'seconds',round(elapsed,3),'top',json.dumps(entries[:12]))
    return elapsed
stop=False; lat=[]; errs=[]
def vu(tok,reqs):
    s=requests.Session(); h={"apikey":KEY,"Authorization":"Bearer "+tok,"Content-Type":"application/json"}
    while not stop:
        for m,u,b in random.sample(reqs,len(reqs)):
            if stop: break
            t=time.time()
            try:
                r=s.request(m,u,headers=h,data=b,timeout=30); lat.append(time.time()-t)
                if r.status_code>=500: errs.append((r.status_code,u.split("/rest/v1/")[-1][:60]))
            except Exception as e: errs.append(("EXC",str(e)[:60]))
            time.sleep(random.uniform(0.5,1.5))
async def main(b):
    toks=tokens(); print("sessions:",len(toks))
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    reqs=[]
    def onreq(r):
        u=r.url
        if "/rest/v1/" not in u: return
        if r.method=="GET" or (r.method=="POST" and "/rpc/" in u and not WRITEY.search(u.split("/rpc/")[-1])):
            reqs.append((r.method,u,r.post_data))
    page.on("request",onreq)
    base={}
    for p in SCREENS:
        base[p]=[round(await timed(page,p),2) for _ in range(2)]
    page.remove_listener("request",onreq)
    uniq=list({(m,u,b) for m,u,b in reqs}); print("recorded read requests:",len(uniq)); json.dump(uniq,open(OUT/"reqs.json","w"))
    if os.environ.get("RECORD_ONLY"): return
    print("BASELINE",json.dumps(base))
    global stop
    th=[threading.Thread(target=vu,args=(t,uniq),daemon=True) for t in toks[:19]]
    [t.start() for t in th]
    await asyncio.sleep(5)
    load={}
    for rnd in range(2):
        for p in SCREENS:
            load.setdefault(p,[]).append(round(await timed(page,p),2))
    stop=True; [t.join(timeout=40) for t in th]
    print("UNDERLOAD",json.dumps(load))
    l=sorted(lat); print("api calls",len(l),"p50",round(statistics.median(l),3),"p95",round(l[int(len(l)*.95)],3),"max",round(l[-1],3),"server errors",len(errs),errs[:6])
    slow={p:v for p,v in load.items() if max(v)>3.0}; print("SCREENS OVER 3s:",slow)
    json.dump({"baseline":base,"load":load,"api":{"n":len(l),"p50":statistics.median(l),"p95":l[int(len(l)*.95)],"max":l[-1],"errors":errs}},open(OUT/"result.json","w"))
if __name__=='__main__': asyncio.run(run(main))
