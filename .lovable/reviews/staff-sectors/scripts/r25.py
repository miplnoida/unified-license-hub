import sys; sys.path.insert(0,'/tmp/ss')
from api import *
L=lambda n: sql(f"select id from licenses where license_number='{n}'"); U=lambda w: sql(f"select id from profiles where email='{lib.E.get(w,w)}'")
def H(l): return sql(f"select md5((select row(x.*)::text from licenses x where id='{l}')||coalesce((select string_agg(r::text,'' order by id) from license_renewals r where license_id='{l}'),'')||coalesce((select string_agg(t::text,'' order by id) from license_terms t where license_id='{l}'),''))")
def act(lab,l,w,k,p={},why=None):
    h=H(l); r=rpc(w,"license_lifecycle_step",{"_license_id":l,"_action_key":k,"_payload":p,"_reason":why or "Renewal review completed on schedule"}); m=r[1] if isinstance(r[1],dict) else {}
    print(f"{lab:52} {str(w)[:16]:16} {k:16} {r[0]} changed={h!=H(l)} {str(m.get('message'))[:70]} {str(m.get('details') or '')[:150]}"); return r
def offer(l,w):
    r=rpc(w,"license_lifecycle_available_actions",{"_license_id":l}); return [(a['key'],[b['label'] for b in a['blockers']]) for a in r[1] if 'RENEW' in a['key']] if r[0]==200 else r
if __name__=="__main__":
    print("history kept:",sql("select l.license_number||' '||r.status||' started and approved by the same person: '||(r.initiated_by=r.reviewed_by) from license_renewals r join licenses l on l.id=r.license_id order by 1").replace("\n","; "))
    l=L("LIC-2026-000002")
    act("officer starts","" or l,"A","START_RENEWAL"); print("offered to the starter:",offer(l,"A")); print("offered to the second officer:",offer(l,"sup"))
    act("the officer who started approves",l,"A","APPROVE_RENEWAL"); act("same, asking to override the block",l,"A","APPROVE_RENEWAL",{"override_blockers":True}); act("same, with a forged marker",l,"A","APPROVE_RENEWAL",{"override_blockers":True,"workflow_mutation_context":"trusted","actor_id":U("sup"),"reviewed_by":U("sup")})
    print("old command, starter:",str(rpc("A","license_lifecycle_action",{"_license_id":l,"_action_key":"APPROVE_RENEWAL","_payload":{"override_blockers":True},"_reason":"Renewal review completed"}))[:170])
    for w in ("A","admin","sup"): print("direct table change by",w,str(rest(w,"PATCH",f"/rest/v1/license_renewals?license_id=eq.{l}&status=eq.in_progress",{"status":"approved","reviewed_by":U("sup")},"return=representation"))[:110])
    act("another regulator's officer approves",l,"other","APPROVE_RENEWAL"); act("read-only approves",l,"ro","APPROVE_RENEWAL")
    act("a different officer approves",l,"sup","APPROVE_RENEWAL"); print("recorded:",sql(f"select p.email||' -> '||q.email||' '||r.status from license_renewals r join profiles p on p.id=r.initiated_by join profiles q on q.id=r.reviewed_by where license_id='{l}' order by r.created_at desc limit 1"))
    l=L("LIC-2026-000004"); act("Super Administrator starts",l,"admin","START_RENEWAL"); print("offered to the Super Administrator:",offer(l,"admin")); act("same Super Administrator approves",l,"admin","APPROVE_RENEWAL"); act("same, override",l,"admin","APPROVE_RENEWAL",{"override_blockers":True})
