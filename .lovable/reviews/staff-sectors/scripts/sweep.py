from api import *
import re
from concurrent.futures import ThreadPoolExecutor as T
WH=["m-conduct-other","m04-supervisor-other@qa.olras.invalid","fp-sup-other","ret-other","corr-other","doc-other"]
Q=[l.split("|") for l in sql("select id,name from licensees l where not ('8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'=any(institution_regulator_ids(l.id)))").splitlines()]
mark=re.compile("|".join([n for _,n in Q]+[i for i,_ in Q]))
fs=[l.split("|") for l in sql("""select p.proname, p.pronargs-p.pronargdefaults, coalesce(array_to_string(p.proargnames[1:p.pronargs-p.pronargdefaults],','),''), coalesce((select string_agg(format_type(t,null),',' order by o) from unnest(p.proargtypes) with ordinality x(t,o) where o<=p.pronargs-p.pronargdefaults),'') from pg_proc p where p.pronamespace='public'::regnamespace and p.prosecdef and p.provolatile<>'v' and p.prokind='f' and p.prorettype<>'trigger'::regtype and p.prorettype<>'boolean'::regtype and has_function_privilege('authenticated',p.oid,'execute')""").splitlines()]
E1=next(i for i,n in Q if n.startswith("Soufriere")); E2=next(i for i,n in Q if n.startswith("Piton"))
def args(f):
    names=[x for x in f[2].split(",") if x]; types=[x for x in f[3].split(",") if x]; out=[]
    if not names: return [{}]
    v={"date":["2025-01-01","2027-12-31"],"integer":[50],"text":None}
    for e in (E1,E2):
        a={}
        for i,(n,t) in enumerate(zip(names,types)):
            if t=="uuid" and re.search("entity|licensee|institution|holder|subject",n): a[n]=e
            elif t=="date": a[n]="2025-01-01" if re.search("from|start",n) else "2027-12-31"
            elif t=="integer": a[n]=50
            elif t=="text" and n=="_stage": a[n]="complaints_received"
            elif t=="text" and re.search("type|kind",n): a[n]="licensee"
            else: return None
        out.append(a)
    return out
calls=[(f[0],a) for f in fs for a in (args(f) or [])]; skipped=sorted({f[0]+"("+f[2]+")" for f in fs if args(f) is None})
print(len(fs),"read routines;",len(calls),"calls per person; not callable generically",len(skipped))
def go(x):
    w,(f,a)=x
    try: s,b=rpc(w,f,a)
    except Exception as e: return w,f,a,0,str(e)[:60]
    t=json.dumps(b); m=set(mark.findall(t)); sent=set(a.values()) if a else set()
    extra={k for k in m if k not in sent}
    return w,f,a,s,(sorted(extra),len(t)) if s==200 and (extra or (sent & {E1,E2} and len(t)>140)) else None
hit={}
for w in WH:
    tok(w)
    with T(8) as p:
        for w_,f,a,s,h in p.map(go,[(w,c) for c in calls]):
            if h: hit.setdefault(f,{})[w_]=(h)
for f in sorted(hit): print(f, {k[:14]:(v[0][:3],v[1]) if isinstance(v,tuple) else v for k,v in hit[f].items()})
open("/tmp/ss/skipped.txt","w").write("\n".join(skipped))
