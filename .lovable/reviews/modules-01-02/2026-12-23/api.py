import os, json, urllib.request, urllib.error
U='http://127.0.0.1:8001'; K=os.environ.get('SUPABASE_ANON_KEY') or os.environ.get('SUPABASE_PUBLISHABLE_KEY')
def req(path,body=None,token=None,method=None,headers=None):
    h={'apikey':K,'Content-Type':'application/json'}
    if token: h['Authorization']='Bearer '+token
    if headers: h.update(headers)
    r=urllib.request.Request(U+path,data=(json.dumps(body).encode() if body is not None else None),headers=h,method=method or ('POST' if body is not None else 'GET'))
    try:
        with urllib.request.urlopen(r,timeout=60) as x:
            t=x.read().decode(); return x.status,(json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t=e.read().decode()
        try: return e.code,json.loads(t)
        except Exception: return e.code,t
def signin(email,pw='DraftDemo!2026'):
    s,b=req('/auth/v1/token?grant_type=password',{'email':email,'password':pw})
    return b.get('access_token') if s==200 else None
def rpc(token,fn,args=None):
    return req('/rest/v1/rpc/'+fn,args or {},token)
