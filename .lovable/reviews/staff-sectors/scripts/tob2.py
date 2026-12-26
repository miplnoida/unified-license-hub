from api import *
from concurrent.futures import ThreadPoolExecutor as T
ts=sql("select c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace where nspname='public' and relkind='r' and c.reltuples<>0 and has_table_privilege('authenticated',c.oid,'select')").split()
def n(t):
    r=rest("other","HEAD",f"/rest/v1/{t}?select=*") if 0 else rest("other","GET",f"/rest/v1/{t}?select=*&limit=1000"); return t,(len(r[1]) if isinstance(r[1],list) else r[0])
def all_(): 
    tok("other")
    with T(12) as x: return dict(x.map(n,ts))
pid="3d15c358-383a-4d29-84c5-da4f3ae90447"
a=all_(); sql(f"update staff_portfolios set status='inactive' where id='{pid}'"); b=all_(); sql(f"update staff_portfolios set status='active' where id='{pid}'")
print(len(ts),"tables; differences with an empty responsibility at the other regulator vs none:",{t:(b[t],a[t]) for t in ts if a[t]!=b[t]})
