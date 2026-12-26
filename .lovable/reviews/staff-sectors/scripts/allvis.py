"""For chosen people: rows visible in every table with an institution column, by regulator of the institution."""
import sys,json; sys.path.insert(0,'/tmp/ss')
import api
from api import sql
R1='7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'
ent={l.split('|')[0]:l.split('|')[1] for l in sql("select id,array_to_string(institution_regulator_ids(id),',') from licensees").splitlines()}
T=[l.split('|') for l in sql("select c.relname, min(a.attname) from pg_class c join pg_attribute a on a.attrelid=c.oid and a.attname in('entity_id','licensee_id','regulator_id') and not a.attisdropped where c.relnamespace='public'::regnamespace and c.relkind in('r','v') and has_table_privilege('authenticated',c.oid,'select') group by 1 order by 1").splitlines()]
people=sys.argv[2:]; out={}
for w in people:
    for t,c in T:
        s,b=api.rest(w,"GET",f"/rest/v1/{t}?select=*&limit=2000")
        if s!=200 or not b: continue
        def r1(x):
            e=x.get('entity_id') or x.get('licensee_id'); 
            if e: return R1 in ent.get(e,'')
            return x.get('regulator_id')==R1
        n=sum(map(r1,b))
        if n: out[f"{w}|{t}"]=n
json.dump(out,open(sys.argv[1],"w"))
print("\n".join(f"{k} {v}" for k,v in out.items()))
