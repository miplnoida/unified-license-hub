import os, json, urllib.request, urllib.error
U="http://127.0.0.1:8001"; ANON=os.environ.get("SUPABASE_ANON_KEY") or os.environ["VITE_SUPABASE_PUBLISHABLE_KEY"]
def _req(path,body=None,token=None,method="POST"):
    h={"apikey":ANON,"Content-Type":"application/json"}
    if token: h["Authorization"]="Bearer "+token
    r=urllib.request.Request(U+path,data=json.dumps(body).encode() if body is not None else None,headers=h,method=method)
    try:
        with urllib.request.urlopen(r) as x: return x.status, json.loads(x.read() or b"null")
    except urllib.error.HTTPError as e:
        t=e.read().decode()
        try: t=json.loads(t)
        except Exception: pass
        return e.code, t
_tok={}
def token(key):
    if key not in _tok:
        em="demo@example.com" if key=="admin" else f"m1011-{key}@qa.olras.invalid"
        pw="DraftDemo!2026" if key=="admin" else os.environ["CERT_V2_DEFAULT_PASSWORD"]
        s,d=_req("/auth/v1/token?grant_type=password",{"email":em,"password":pw}); _tok[key]=d["access_token"]
    return _tok[key]
def rpc(key,fn,args):
    s,d=_req("/rest/v1/rpc/"+fn,args,token(key) if key else None)
    msg=d.get("message") if isinstance(d,dict) else d
    return s,msg
def show(label,res):
    s,m=res; print(f"{label}: {s} {str(m)[:170]}")
