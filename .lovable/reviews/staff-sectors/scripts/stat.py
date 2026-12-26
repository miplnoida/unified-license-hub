import sys; sys.path.insert(0,'/tmp/ss')
from api import *; import lib,json,re
lib.E["t1"]="two-regulators-201@qa.olras.invalid"
fs=sql("select p.proname from pg_proc p where pronamespace='public'::regnamespace and pronargs=pronargdefaults and has_function_privilege('authenticated',p.oid,'execute') and prosecdef and provolatile<>'v' and prorettype<>'trigger'::regtype and prosrc ~* '(applications|licenses|licensees|payments|complaints|examinations|return_filings|returns_filed|fp_assessments|supervisory_|enforcement|get_application_list)' group by 1 order by 1").split("\n"); print(len(fs))
def nums(o,pre=""):
    if isinstance(o,dict): 
        for k,v in o.items(): yield from nums(v,pre+"."+k)
    elif isinstance(o,list):
        yield (pre+"[]",len(o))
    elif isinstance(o,(int,float)) and not isinstance(o,bool): yield (pre,o)
for f in fs:
    try: s,b=rpc("t1",f,{})
    except Exception as e: print(f,"ERR",e); continue
    if s!=200: continue
    n=[(k,v) for k,v in nums(b) if v]; 
    if n: print(f,n[:9])
