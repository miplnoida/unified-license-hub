from api import *
def t(who,name,args,n=5):
    r=[]; 
    for _ in range(n):
        a=time.time(); s,b=rpc(who,name,args); r.append((time.time()-a)*1000)
    c=(b[0].get("total_count") if isinstance(b,list) and b else (len(b) if isinstance(b,list) else str(b)[:90]))
    print(f"{who:6} {name:42} {s} median {st.median(r):7.0f} ms  max {max(r):7.0f} ms  total={c}",flush=True)
L=dict(_page=0,_page_size=25,_search=None,_search_mode=None,_status="all",_version_id=None,_sort_by="created_at",_sort_dir="desc")
for w in ("app","A","sup","other","admin"):
    t(w,"get_application_list_page",L); t(w,"application_work_queue",{},3); t(w,"supervisory_dashboard_application_summary",{},3)
