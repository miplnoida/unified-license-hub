from api import *
pid=sql("select string_agg(id::text,',') from payments").split(","); 
for w in("fin","A","ro","admin","m-outofscope","m-institution-a",None,"app"):
    s,b=rpc(w,"payment_application_labels",{"_payment_ids":pid}); print(w,s,[(x['application_number'],x['applicant_name'],x['license_type']) for x in b] if isinstance(b,list) else b.get('message'), '| applications opened:',len(rest(w,"GET","/rest/v1/applications?select=id")[1]) if w else '')
