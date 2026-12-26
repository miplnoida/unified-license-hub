"""Everything an institution user or applicant can list, table by table."""
from api import *
import sys
T=sql("select c.relname from pg_class c where relnamespace='public'::regnamespace and relkind in('r','v') and has_table_privilege('authenticated',c.oid,'select') order by 1").split()
own=None
for w in sys.argv[1:]:
    o=[]
    for t in T:
        c,b=rest(w,"GET",f"/rest/v1/{t}?select=*&limit=1000")
        if c==200 and b: o.append(f"{t}:{len(b)}")
    print(w,len(o),' '.join(o))
