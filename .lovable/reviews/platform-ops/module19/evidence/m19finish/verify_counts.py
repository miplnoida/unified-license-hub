import os,json,time,requests,hashlib,sys
SB='https://sndfttzqmbkmkcnrvpfn.supabase.co'; KEY='sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg'
password=os.environ['CERT_V2_DEFAULT_PASSWORD']

def token(account):
 r=requests.post(SB+'/auth/v1/token?grant_type=password',headers={'apikey':KEY,'Content-Type':'application/json'},json={'email':account+'@mishainfotech.com','password':password},timeout=30); r.raise_for_status(); return r.json()['access_token']
def call(tok,name,args):
 t=time.perf_counter(); r=requests.post(SB+'/rest/v1/rpc/'+name,headers={'apikey':KEY,'Authorization':'Bearer '+tok,'Content-Type':'application/json'},json=args,timeout=60); dt=time.perf_counter()-t
 if r.status_code!=200: raise RuntimeError(f'{name}: {r.status_code} {r.text[:200]}')
 return dt,r.json()
def app_page(tok,st=None,sl=None,sg=None,sector=None,size=1,sort_dir='desc'):
 return call(tok,'get_application_list_page',{'_page':0,'_page_size':size,'_search':None,'_search_mode':'contains','_status':st,'_version_id':None,'_sort_by':'created_at','_sort_dir':sort_dir,'_licensee_id':None,'_sector_id':sector,'_sla':sl,'_status_group':sg})[1]
def total(rows): return int(rows[0]['total_count']) if rows else 0
variants=[('all',None,None,None),('pending',None,'pending',None),('slaBreached',None,'breached',None),('slaDueSoon',None,'due_soon',None),('draft','draft',None,None),('submitted','submitted',None,None),('inProgress','in_progress',None,None),('approved',None,None,'approved'),('rejected',None,None,'rejected'),('returned',None,None,'returned')]
accounts=['licensing_supervisor','prudential_analyst','auditor','complaints_officer','returns_officer','inspector','system_administrator']
baseline={x['account']:x['data'] for x in json.load(open('/tmp/m19finish/baseline.json'))}
failures=[]; after=[]; timings={}
sector_ids=[]
for account in accounts:
 tok=token(account)
 if account=='licensing_supervisor':
  r=requests.get(SB+'/rest/v1/sectors?select=id&order=id&limit=3',headers={'apikey':KEY,'Authorization':'Bearer '+tok},timeout=30); r.raise_for_status(); sector_ids=[None]+[x['id'] for x in r.json()]
 for sector in sector_ids:
  dt,combined=call(tok,'supervisory_dashboard_application_summary',{'_sector_id':sector}); timings.setdefault(account,[]).append(dt)
  expected={}
  for name,st,sl,sg in variants: expected[name]=total(app_page(tok,st,sl,sg,sector))
  actual=combined['applications']
  if actual!=expected: failures.append({'account':account,'sector':sector,'kind':'counts','expected':expected,'actual':actual})
  pending=app_page(tok,sl='pending',sector=sector,size=5,sort_dir='asc')
  expected_pending=[{k:row[k] for k in ['id','application_number','created_at','status']} for row in pending]
  if combined['pending_applications']!=expected_pending: failures.append({'account':account,'sector':sector,'kind':'priority','expected':expected_pending,'actual':combined['pending_applications']})
  print('match',account,'sector',sector or 'all','combined_seconds',round(dt,3),'all',actual['all'])
 if sector is None or True:
  times=[]
  for _ in range(2):
   dt,data=call(tok,'supervisory_dashboard_operational_summary',{'_sector_id':None,'_regulator_id':None}); times.append(dt)
  after.append({'account':account,'sector_id':None,'data':data})
  if data!=baseline[account]: failures.append({'account':account,'kind':'whole_summary','expected':baseline[account],'actual':data})
  print('whole summary',account,'seconds',[round(x,3) for x in times],'identical',data==baseline[account])
r=requests.post(SB+'/rest/v1/rpc/supervisory_dashboard_application_summary',headers={'apikey':KEY,'Content-Type':'application/json'},json={'_sector_id':None},timeout=30)
print('signed out helper status',r.status_code)
if r.status_code!=401: failures.append({'kind':'signed_out','status':r.status_code,'body':r.text[:200]})
json.dump({'failures':failures,'after':after,'timings':timings},open('/tmp/m19finish/verification.json','w'),sort_keys=True)
print('FAILURES',len(failures))
if failures: print(json.dumps(failures[:3],indent=2)); sys.exit(1)
print('All counts, priority rows and whole summaries match; signed out refused.')
