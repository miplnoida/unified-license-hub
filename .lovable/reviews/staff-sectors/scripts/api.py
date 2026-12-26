import sys,time,json,os,urllib.request,statistics as st
sys.path.insert(0,'/tmp/ss')
import lib
_T={}
def tok(who):
    if who not in _T or time.time()-_T[who][1]>3000:
        rq=urllib.request.Request("http://127.0.0.1:8001/auth/v1/token?grant_type=password",data=json.dumps({"email":lib.E.get(who,who),"password":lib.PW}).encode(),headers={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json"})
        _T[who]=(json.load(urllib.request.urlopen(rq))["access_token"],time.time())
    return _T[who][0]
lib.token=tok
rest,rpc,sql=lib.rest,lib.rpc,lib.sql
