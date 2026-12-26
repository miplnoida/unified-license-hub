import sys; sys.path.insert(0,'/tmp/ss')
import api; from lib import *
T=sql("select id from correspondence_threads limit 1"); H=lambda: sql("select md5(string_agg(t::text,'' order by id)) from correspondence_threads t")+sql("select count(*) from correspondence_messages")
U=lambda e: sql(f"select id from profiles where email='{E[e]}'")
print("who can read the conversation (row, case, queue, messages)")
for w in("corr","A","m-supervisor","fin","m-readonly","admin","m-institution-a","corr-other","other","m04-supervisor-other@qa.olras.invalid","ret-other","m-conduct-other","m-institution-b","h.marquis@qa.olras.invalid",None):
    r=rest(w,"GET",f"/rest/v1/correspondence_threads?id=eq.{T}&select=reference"); m=rest(w,"GET",f"/rest/v1/correspondence_messages?thread_id=eq.{T}&select=id"); c=rpc(w,"correspondence_thread_case",{"_thread_id":T}); q=rpc(w,"correspondence_work_queue",{"_filters":{}}); print(f"{str(w)[:34]:35}",len(r[1]) if r[0]==200 else r[0], c[0], q[1].get('total') if isinstance(q[1],dict) and q[0]==200 else q[0], len(m[1]) if m[0]==200 else m[0])
h=H()
def q(l,w,fn,a): r=rpc(w,fn,a); print(f"{l:40} {str(w)[:28]:28} {r[0]} changed={h!=H()} {(r[1] or {}).get('message') if isinstance(r[1],dict) else r[1]}"[:200])
for w in("corr-other","other","m-readonly","m-institution-b",None):
    q("take it over",w,"assign_correspondence",{"_thread_id":T,"_unit":"Registry","_officer":None,"_officer_id":U("corr-other")}); q("close it",w,"close_correspondence",{"_thread_id":T,"_notes":"Attempt for the refusal check"}); q("write in it",w,"post_correspondence_message",{"_thread_id":T,"_body":"Attempt","_is_internal_note":False}); q("reclassify it",w,"classify_correspondence",{"_thread_id":T,"_category":"General","_priority":"high","_tags":[]})
q("give it to another regulator's officer","corr","assign_correspondence",{"_thread_id":T,"_unit":"Registry","_officer":None,"_officer_id":U("corr-other")}); q("give it to an institution user","corr","assign_correspondence",{"_thread_id":T,"_unit":"Registry","_officer":None,"_officer_id":U("m-institution-a")})
q("record a letter for another regulator's firm","corr","create_correspondence_thread",{"_subject":"Attempt","_summary":None,"_sender_name":"X","_sender_org":None,"_sender_email":None,"_channel":"email","_category":"general","_priority":"normal","_licensee_id":"00000000-0000-4000-8000-0000000014b3","_tags":[],"_body":"Attempt","_thread_type":"general_correspondence"})
print("NOTHING CHANGED",h==H())
