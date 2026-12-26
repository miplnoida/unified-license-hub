import sys; sys.path.insert(0,'/tmp/ss')
from api import *
import urllib.parse
V=[l.split("|") for l in sql("select g.document_reference,g.id,v.id,v.bucket,v.storage_path,g.entity_type,g.entity_id from document_groups g join document_versions v on v.group_id=g.id order by 1").splitlines()]
def f(w,b,p):
    rq=urllib.request.Request("http://127.0.0.1:8001/storage/v1/object/"+b+"/"+urllib.parse.quote(p),headers={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+(tok(w) if w else os.environ["SUPABASE_ANON_KEY"])})
    try: return str(len(urllib.request.urlopen(rq).read()))
    except urllib.error.HTTPError as e: return "refused"
print("person | register list | document page | rows | version rows | download command | file itself | search by name")
for w in ("doc","doc-other","A","B","C","sup","app","other","m-examiner","m-outofscope","fin","ro","m-institution-a","m-institution-b","h.marquis@qa.olras.invalid",None):
    q=rpc(w,"dms_search_documents",{"_search":None}); ls=len(q[1]) if q[0]==200 else q[0]
    pg=sum(rpc(w,"dms_get_document",{"_group_id":v[1]})[0]==200 for v in V)
    r=rest(w,"GET","/rest/v1/document_groups?select=id"); r=len(r[1]) if r[0]==200 else r[0]
    vr=rest(w,"GET","/rest/v1/document_versions?select=id"); vr=len(vr[1]) if vr[0]==200 else vr[0]
    d=sum(rpc(w,"dms_record_download",{"_version_id":v[2]})[0]==200 for v in V); fl=sum(f(w,v[3] or "secure-documents",v[4])!="refused" for v in V)
    print(f"{str(w)[:30]:30} | {ls} | {pg} | {r} | {vr} | {d} | {fl}")
h=lambda: sql("select md5(string_agg(g::text,'' order by id)) from document_groups g")
x=h()
for w in ("doc-other","A","m-institution-b",None):
    for fn,a in (("dms_classify",{"_group_id":V[0][1],"_category_code":"OTHER","_type_code":None,"_confidentiality":"public","_reason":"Attempt to reclassify"}),("dms_soft_delete",{"_group_id":V[0][1],"_reason":"Attempt to remove"}),("dms_verify",{"_group_id":V[0][1],"_decision":"verified","_note":"Attempt"}),("dms_place_hold",{"_group_id":V[0][1],"_reason":"Attempt","_reference":"x"})): print("change attempt",w,fn,rpc(w,fn,a)[0])
    print("direct change",w,rest(w,"PATCH",f"/rest/v1/document_groups?id=eq.{V[0][1]}",{"display_name":"changed"},"return=representation")[:2])
print("NOTHING CHANGED",x==h())
