import sys; sys.path.insert(0,'/tmp/ss')
from api import *
import re
from collections import Counter
print("== what each person reads in the activity log")
for w in ("A","other","m-readonly","fp","fp-other","ret","ret-other","sup","struct","aud","m-institution-a","h.marquis@qa.olras.invalid",None):
    c=Counter(); t=time.time()
    for o in range(0,8000,1000):
        s,r=rest(w,"GET",f"/rest/v1/audit_logs?select=entity_type&order=id&limit=1000&offset={o}")
        if s!=200 or not r: 
            if s not in (200,): c[f"refused {s}"]+=1
            break
        c.update(x["entity_type"] for x in r)
    sens={k:v for k,v in c.items() if re.match("fp_|notif|profile|return|appli|payment|compl|license|file",k)}
    print(f"{str(w)[:26]:26} total {sum(c.values()):5} {time.time()-t:4.1f}s case and personal records: {dict(sens)}")
print("== security events"); 
for w in ("struct","aud","A","m-readonly","m-institution-a",None): r=rest(w,"GET","/rest/v1/security_event_logs?select=id&limit=1000"); print(str(w)[:20],r[0],len(r[1]) if isinstance(r[1],list) else "")
n=lambda: sql("select (select count(*) from audit_logs)||'/'||(select count(*) from security_event_logs)")+sql("select md5(string_agg(a::text,'' order by id)) from audit_logs a where created_at<now()-interval '10 minutes'")
i=sql("select id from audit_logs where action='profile.updated' or action ~* 'profile' order by created_at desc limit 1"); j=sql("select id from security_event_logs order by created_at desc limit 1"); x=n()
print("== entries cannot be changed, removed or invented")
for w in ("struct","aud","A","admin","m-institution-a",None):
    a=rest(w,"PATCH",f"/rest/v1/audit_logs?id=eq.{i}",{"action":"changed"},"return=representation"); b=rest(w,"DELETE",f"/rest/v1/audit_logs?id=eq.{i}",None,"return=representation"); c=rest(w,"DELETE",f"/rest/v1/security_event_logs?id=eq.{j}",None,"return=representation"); d=rest(w,"PATCH",f"/rest/v1/security_event_logs?id=eq.{j}",{"severity":"low"},"return=representation")
    print(str(w)[:20],"change",a[0],a[1] if a[0]==200 else "","remove",b[0],b[1] if b[0]==200 else "","event remove",c[0],c[1] if c[0]==200 else "","event change",d[0],d[1] if d[0]==200 else "")
r=rest("A","POST","/rest/v1/audit_logs",{"action":"invented","entity_type":"application","entity_id":"x","user_id":sql(f"select id from profiles where email='{lib.E['sup']}'")}); print("A writes an entry in someone else's name",r[0],str(r[1])[:90])
print("ENTRIES UNCHANGED",x==n())
print("== export")
for w in ("A","m-institution-a",None,"struct"): r=rpc(w,"request_export_job",{"_source":"audit_logs","_date_from":None,"_date_to":None,"_module":None,"_justification":"" if w=="struct" else "Attempt for the refusal check"}); print(str(w)[:20],r[0],str(r[1])[:140])
print(sql("select pg_get_function_arguments(oid) from pg_proc where proname='request_export_job'"))
