from api import *
n=lambda x: sql(f"select id from licenses where license_number='LIC-2026-00000{x}'"); L1,L3=n(2),n(3)
H=lambda: sql("select md5(string_agg(l::text,'' order by id)) from licenses l")+sql("select count(*) from license_actions")+"/"+sql("select count(*) from license_lifecycle_stages") if 0 else sql("select md5(string_agg(l::text,'' order by id)) from licenses l")+"/"+sql("select count(*) from license_actions")
FN=os.environ.get("FN","license_lifecycle_step")
def q(l,w,L,k,p={},r="Attempt for the refusal check"):
    h=H(); s,b=rpc(w,FN,{"_license_id":L,"_action_key":k,"_payload":p,"_reason":r}); m=(str(b.get('message'))+' - '+str(b.get('details'))) if isinstance(b,dict) else str(b); print(f"{l:44} {str(w)[:26]:26} {k:28} {s} changed={h!=H()} {m[:150]}",flush=True)
P=("other","m-readonly","ro","fin","app","h.marquis@qa.olras.invalid","m-institution-a","B",None)
if "before" in sys.argv:
    for w in P: q("start a renewal",w,L1,"START_RENEWAL")
    q("Banking-only officer, Real Estate licence","C",L3,"START_RENEWAL")
    for k in("APPROVE_RENEWAL","REFUSE_RENEWAL","REQUEST_RENEWAL_INFORMATION"): q("no renewal open","sup",L1,k)
    q("unknown action","sup",L1,"RENEW_NOW"); q("unknown licence","sup","00000000-0000-4000-8000-00000000dead","START_RENEWAL")
if "after" in sys.argv:
    q("officer of another sector","C",L3,"REQUEST_RENEWAL_INFORMATION"); q("start a second renewal","A",L1,"START_RENEWAL"); q("the officer who started approves","A",L1,"APPROVE_RENEWAL",{"new_valid_until":"2028-12-24"})
    for w in P: q("approve the renewal",w,L1,"APPROVE_RENEWAL",{"new_valid_until":"2028-12-24"})
    q("approve without the new date","sup",L1,"APPROVE_RENEWAL"); q("refuse without a reason","sup",L1,"REFUSE_RENEWAL",{},None); q("new date before the current end","sup",L1,"APPROVE_RENEWAL",{"new_valid_until":"2026-12-24"})
