from api import *
P,V=[sql(f"select id from licensees where name='{n}'") for n in("Piton Commercial Bank Ltd","Vieux Fort Credit Union Ltd")]
lic=lambda e: sql(f"select l.id from licenses l where entity_for_license(l.id)='{e}' limit 1")
LP,LV=lic(P),lic(V); app=sql(f"select application_id from licenses where id='{LP}'")
f=sql(f"select file_path from file_uploads where entity_type='application' limit 1")
def show(label,who,s,b):
    m=(b.get("message") or b.get("code") or json.dumps(b)) if isinstance(b,dict) else json.dumps(b); print(f"{label:46}{str(who):12}{s} {str(m)[:150]}")
def r(l,w,fn,a): show(l,w,*rpc(w,fn,a))
for w in("other","B","ro","m-examiner","m-readonly","fp","m-outofscope","m-institution-a",None,"admin"):
    print("==",w)
    for n,e,l in(("Piton/QAB1",P,LP),("VieuxFort/FSRA",V,LV)):
        show(n+" institution",w,*rest(w,"GET",f"/rest/v1/licensees?id=eq.{e}&select=name")); show(n+" licence",w,*rest(w,"GET",f"/rest/v1/licenses?id=eq.{l}&select=license_number"))
        r(n+" licence case","%s"%w if w else None,"license_case",{"_license_id":l,"_audience":"internal"}); r(n+" fee ledger",w,"license_fee_ledger",{"_license_id":l})
        s,b=rpc(w,"entity360_overview",{"_entity_id":e}); print(f"{n+' profile':46}{str(w):12}{s}", {k:v for k,v in (b.get('sections') or b.get('permissions') or {}).items() if v} if s==200 else b.get('message'), list(b)[:25] if s==200 else '')
        show(n+" enforcement section",w,*rpc(w,"entity360_section",{"_entity_id":e,"_section":"documents"}))
        r(n+" suspend",w,"license_lifecycle_action",{"_license_id":l,"_action_key":"BEGIN_SUSPENSION","_reason":"Boundary check only"}) if (w!="admin" and not(w in("B",) and e==P) and not (w=="other" and e==V)) else None
        show(n+" edit",w,*rest(w,"PATCH",f"/rest/v1/licensees?id=eq.{e}",{"name":"X"},"return=representation")) if (w not in("admin",) and not(w=="B" and e==P) and not (w=="other" and e==V)) else None
    show("register",w,*(lambda s,b:(s,[x['license_number'] for x in b] if isinstance(b,list) else b))(*rpc(w,"license_register_page",{})))
    show("search",w,*(lambda s,b:(s,[x['legal_name'] for x in b] if isinstance(b,list) else b))(*rpc(w,"entity_registry_search",{"_criteria":{}})))
    show("QAB1 application",w,*rest(w,"GET",f"/rest/v1/applications?id=eq.{app}&select=application_number"))
    show("private file",w,*(lambda s,b:(s,'file' if s==200 else b))(*[ (lambda:0)() or rest(w,"POST","/storage/v1/object/sign/secure-documents/"+f,{"expiresIn":60})][0]))
