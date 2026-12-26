import sys; sys.path.insert(0,'/tmp/ss')
from api import *; import datetime as dt
L={n:sql(f"select id from licenses where license_number='LIC-2026-{n}'") for n in ("000001","000002","000003","000004","001401","001402","001403")}
H=lambda l:sql(f"select md5(coalesce((select l::text from licenses l where id='{l}'),'')||coalesce((select string_agg(m::text,'' order by id) from license_lifecycle_matters m where license_id='{l}'),'')||coalesce((select string_agg(m::text,'' order by id) from license_renewals m where license_id='{l}'),'')||(select count(*) from license_actions where license_id='{l}'))")
bad=[]
def step(lab,who,lic,key,exp,p={},why="Combined release regression check"):
    l=L[lic]; h=H(l); s,b=rpc(who,"license_lifecycle_step",{"_license_id":l,"_action_key":key,"_payload":p,"_reason":why}); ch=h!=H(l)
    ok=(s==200)==exp and ch==exp; 
    if not ok: bad.append(lab)
    print("PASS" if ok else "FAIL",f"{lab:58} {str(who):12} {key:28} {s} changed={ch} {'' if s==200 else (str(b.get('message'))+' '+str(b.get('details') or ''))[:120]}"); return b
st=lambda n:sql(f"select status||'/'||coalesce(pending_status,'-') from licenses where id='{L[n]}'")
today=dt.date.today().isoformat() if False else sql("select current_date")
D=lambda n:sql(f"select current_date+{n}")
LB={"legal_basis":"Section 12 of the governing Act","effective_date":today}
