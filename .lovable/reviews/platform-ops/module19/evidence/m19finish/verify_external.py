import os,requests,json
SB='https://sndfttzqmbkmkcnrvpfn.supabase.co'; KEY='sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg'
accounts=['entity_ppoc@mishainfotech.com','applicant@mishainfotech.com','licensee_primary@mishainfotech.com','qa-e3-primary@qa.olras.invalid']
variants=[('all',None,None,None),('pending',None,'pending',None),('slaBreached',None,'breached',None),('slaDueSoon',None,'due_soon',None),('draft','draft',None,None),('submitted','submitted',None,None),('inProgress','in_progress',None,None),('approved',None,None,'approved'),('rejected',None,None,'rejected'),('returned',None,None,'returned')]
def call(tok,name,args):
 r=requests.post(SB+'/rest/v1/rpc/'+name,headers={'apikey':KEY,'Authorization':'Bearer '+tok,'Content-Type':'application/json'},json=args,timeout=60)
 if r.status_code!=200: raise RuntimeError(f'{name} {r.status_code} {r.text[:150]}')
 return r.json()
checked=0
for email in accounts:
 r=requests.post(SB+'/auth/v1/token?grant_type=password',headers={'apikey':KEY,'Content-Type':'application/json'},json={'email':email,'password':os.environ['CERT_V2_DEFAULT_PASSWORD']},timeout=30)
 if r.status_code!=200: print('sign-in unavailable',email,r.status_code); continue
 tok=r.json()['access_token']; combined=call(tok,'supervisory_dashboard_application_summary',{'_sector_id':None}); expected={}
 for name,st,sl,sg in variants:
  rows=call(tok,'get_application_list_page',{'_page':0,'_page_size':1,'_search':None,'_search_mode':'contains','_status':st,'_version_id':None,'_sort_by':'created_at','_sort_dir':'desc','_licensee_id':None,'_sector_id':None,'_sla':sl,'_status_group':sg})
  expected[name]=int(rows[0]['total_count']) if rows else 0
 assert combined['applications']==expected,(email,expected,combined['applications'])
 print('external match',email,expected); checked+=1
print('external accounts checked',checked)
