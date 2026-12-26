import sys; sys.path.insert(0,'/tmp/ss')
from api import *; import lib
lib.E["t1"]="two-regulators-201@qa.olras.invalid"; lib.E["t2"]="one-regulator-202@qa.olras.invalid"
for w in ("t1","t2","A","other","m-institution-a"):
    r=rest(w,"GET","/rest/v1/applications?select=application_number,license_type,regulator_id"); print(w,r[0],len(r[1]),[x['license_type'][:20] for x in r[1]])
import inspect
for w in ("t1","t2","A","other"):
    s=rpc(w,"get_application_list_stats",{}); g=rpc(w,"get_application_list_page",{}); print(w,s[0],str(s[1])[:200],"|",g[0],str(g[1])[:160])
