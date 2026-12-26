"""Which uploaded files and rows each staff member opens; plus returns rows."""
import sys,json; sys.path.insert(0,'/tmp/ss')
import api,lib
from api import rest,sql
out={}
F=[l.split('|') for l in sql("select id,entity_type,file_path from file_uploads order by 1").splitlines()]
staff=sql("select email from profiles where is_internal_staff(id) or email like '%institution%' order by 1").splitlines()
for w in staff:
    try: api.tok(w)
    except Exception as e: out[w]="no sign-in"; continue
    s,b=rest(w,"GET","/rest/v1/file_uploads?select=id"); rows=len(b) if s==200 else s
    op=0
    for i,t,p in F:
        r=lib.rpc(w,"sec_secure_document_readable",{"_name":p}); op+= r[1] is True
    s,b=rest(w,"GET","/rest/v1/return_filings?select=id"); s2,b2=rest(w,"GET","/rest/v1/reporting_periods?select=id")
    out[w]=f"rows {rows} files {op} returns {len(b) if s==200 else s} periods {len(b2) if s2==200 else s2}"
json.dump(out,open(sys.argv[1],"w")); print("\n".join(f"{k}: {v}" for k,v in out.items()))
