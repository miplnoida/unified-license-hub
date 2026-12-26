import sys; sys.path.insert(0,'/tmp/ss')
from api import *
U=lambda w: sql(f"select id from profiles where email='{lib.E.get(w,w)}'"); O2=U("draft-officer-two"); INS=lib.S["Insurance"]
L=sql("select id from licenses").split(); a=sql("select pg_get_function_arguments('license_case(uuid,text)'::regprocedure)")
k=a.split(",")[1].split()[0]; print("licence cases opened by the officer whose last responsibility ended:",sum(rpc("draft-officer-two","license_case",{"_license_id":l,k:"internal"})[0]==200 for l in L),"of",len(L),"| supervisor:",sum(rpc("sup","license_case",{"_license_id":l,k:"internal"})[0]==200 for l in L))
H=lambda: sql("select md5(coalesce((select string_agg(p::text,'' order by id) from staff_portfolios p),'')||coalesce((select string_agg(s::text,'' order by id) from staff_portfolio_scopes s),'')||(select string_agg(u::text,'' order by id) from sec_user_roles u))")
fn=sql("select id from regulatory_functions where key='licensing'"); R1=lib.R1; pid=sql(f"select id from staff_portfolios where user_id='{U('A')}' and regulatory_function_id='{fn}'"); sc=sql(f"select id from staff_portfolio_scopes where portfolio_id='{pid}' and ended_at is null limit 1"); role=sql("select id from sec_roles where name='Licensing Supervisor'"); perm=sql("select string_agg(column_name,',') from information_schema.columns where table_name='sec_user_roles'")
h=H(); n=0
print("S25 attempts from people without the right")
for w in ("A","C","ro","sup","app","fin","aud","other","m04-supervisor-other@qa.olras.invalid","m-institution-a","h.marquis@qa.olras.invalid",None):
    res=[]
    for f,b in (("staff_sector_responsibilities_change",{"_user_id":U("A"),"_sector_id":INS,"_function_ids":[fn]}),("staff_sector_responsibilities_change",{"_user_id":U(w) if w else O2,"_sector_id":INS,"_function_ids":[fn]}),("staff_portfolio_scope_remove",{"_scope_id":sc}),("staff_portfolio_scope_add",{"_portfolio_id":pid,"_scope_kind":"sector","_sector_id":INS}),("staff_portfolio_end",{"_portfolio_id":pid}),("staff_portfolio_upsert",{"_user_id":U("A"),"_regulator_id":R1,"_regulatory_function_id":fn})):
        res.append(rpc(w,f,b)[0]); n+=1
    for m,p,b in (("POST","/rest/v1/staff_portfolio_scopes",{"portfolio_id":pid,"scope_kind":"sector","sector_id":INS}),("PATCH",f"/rest/v1/staff_portfolio_scopes?id=eq.{sc}",{"ended_at":"2026-12-24T00:00:00Z"}),("DELETE",f"/rest/v1/staff_portfolios?id=eq.{pid}",None),("POST","/rest/v1/sec_user_roles",{"user_id":U("A"),"role_id":role})):
        r=rest(w,m,p,b,"return=representation"); res.append(r[0] if r[0]!=200 else ("CHANGED" if r[1] else "no row")); n+=1
    print(f"{str(w)[:34]:34}",res)
print("S25 the administrator's own limits"); 
for l,b in (("gives themselves a sector",{"_user_id":U("struct"),"_sector_id":INS,"_function_ids":[fn]}),("officer of another regulator",{"_user_id":U("other"),"_sector_id":INS,"_function_ids":[fn]}),("institution user",{"_user_id":U("m-institution-a"),"_sector_id":INS,"_function_ids":[fn]}),("unknown sector",{"_user_id":O2,"_sector_id":O2,"_function_ids":[fn]}),("no area of work",{"_user_id":O2,"_sector_id":INS,"_function_ids":[]}),("ends before it starts",{"_user_id":O2,"_sector_id":INS,"_function_ids":[fn],"_effective_from":"2027-02-01T00:00:00Z","_effective_to":"2027-01-01T00:00:00Z"})): r=rpc("struct","staff_sector_responsibilities_change",b); print(f"  {l:34}",r[0],str(r[1].get('message') if isinstance(r[1],dict) else r[1])[:110])
print("attempts",n,"NOTHING CHANGED",h==H())
