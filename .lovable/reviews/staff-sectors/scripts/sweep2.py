from api import *
import re
from concurrent.futures import ThreadPoolExecutor as T
WH=sys.argv[1:] or ["m-conduct-other","m04-supervisor-other@qa.olras.invalid","fp-sup-other","ret-other","corr-other","doc-other"]
F="'8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'"; q=lambda s: (sql(s).splitlines() or [None])[:3]
notF=f"not ({F}=any(institution_regulator_ids(%s)))"
cols={t:c for t,c in (l.split("|") for l in sql("select c.relname, min(a.attname) from pg_class c join pg_attribute a on a.attrelid=c.oid and a.attname in('entity_id','licensee_id') where c.relnamespace='public'::regnamespace and relkind='r' group by 1").splitlines())}
def ids(t,extra=""):
    c=cols.get(t)
    try: return [x for x in q(f"select id from {t} where "+(notF%c if c else "true")+extra+" limit 3") if x]
    except Exception as e: return []
M={"_application_id":q("select id from applications order by application_number desc limit 3"),"_license_id":q("select id from licenses where regulator_id::text<>"+F+" limit 3"),"_license":None,"_complaint_id":q("select id from complaints where regulator_id is distinct from "+F+" limit 3"),
"_assessment_id":ids("prudential_assessments")+q("select id from fp_assessments limit 2")+ids("supervisory_assessment")[:1],"_filing_id":ids("return_filings"),"_examination_id":ids("examinations"),"_finding_id":ids("supervisory_finding")+q("select id from examination_findings limit 2")+ids("conduct_findings")[:1],"_investigation_id":ids("conduct_investigations"),"_thread_id":q("select id from correspondence_threads limit 3"),"_appeal_id":q("select id from enforcement_appeals limit 1") if sql("select to_regclass('enforcement_appeals')") else [],
"_action_id":ids("enforcement_actions")+ids("conduct_actions")[:1],"_determination_id":q("select id from fp_determinations limit 2"),"_case_id":ids("enforcement_actions")[:1],"_profile_id":q("select individual_id from fp_assessments limit 2"),"_document_id":q("select id from documents limit 3"),"_payment_id":q("select id from payments limit 3"),"_plan_id":ids("supervisory_plan"),"_sector_id":[lib.S["Banking"]],"_regulator_id":[lib.R1],"_signal_id":q("select id from conduct_signals limit 1"),"_alert_id":q("select id from conduct_alerts limit 1")}
M["_license"]=M["_license_id"]; M["_application_ids"]=None
print({k:len([x for x in v if x]) for k,v in M.items() if v})
fs=[l.split("|") for l in sql("""select p.proname, array_to_string(p.proargnames[1:p.pronargs-p.pronargdefaults],','), (select string_agg(format_type(t,null),',' order by o) from unnest(p.proargtypes) with ordinality x(t,o) where o<=p.pronargs-p.pronargdefaults) from pg_proc p where p.pronamespace='public'::regnamespace and p.prosecdef and p.provolatile<>'v' and p.prokind='f' and p.pronargs-p.pronargdefaults>0 and p.prorettype<>'boolean'::regtype and has_function_privilege('authenticated',p.oid,'execute')""").splitlines()]
calls=[];skip=[]
for f,ns,ts in fs:
    names,types=ns.split(","),ts.split(","); a={};key=None;ok=True
    for n,t in zip(names,types):
        if t=="uuid" and n in M and M[n] and any(M[n]) and key is None: key=n
        elif t=="uuid" and n in M and M[n] and any(M[n]): a[n]=M[n][0]
        elif t=="date" or t.startswith("timestamp"): a[n]="2025-01-01" if re.search("from|start",n) else "2027-12-31"
        elif t=="integer": a[n]=50
        else: ok=False
    if ok and key: calls+=[(f,{**a,key:x}) for x in M[key] if x]
    else: skip.append(f"{f}({ns})")
print(len({c[0] for c in calls}),"routines",len(calls),"calls per person; not covered",len(skip)); open("/tmp/ss/skipped2.txt","w").write("\n".join(skip))
hit={}
def go(x):
    w,(f,a)=x
    try: s,b=rpc(w,f,a)
    except Exception as e: return w,f,0
    return w,f,(len(json.dumps(b)) if s==200 and b not in (None,[],{},"",0,False) else 0),json.dumps(b)[:150]
for w in WH:
    tok(w)
    with T(8) as p:
        for r in p.map(go,[(w,c) for c in calls]):
            if r[2]: hit.setdefault(r[1],{}).setdefault(r[0][:15],(r[2],r[3]))
for f in sorted(hit): print(f,{k:v[0] for k,v in hit[f].items()},next(iter(hit[f].values()))[1])
