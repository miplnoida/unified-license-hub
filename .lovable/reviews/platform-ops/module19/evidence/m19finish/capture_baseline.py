import os,json,time,requests,hashlib
SB='https://sndfttzqmbkmkcnrvpfn.supabase.co'; KEY='sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg'
accounts=['licensing_supervisor','prudential_analyst','auditor','complaints_officer','returns_officer','inspector','system_administrator']
sectors=[None]
out=[]
for account in accounts:
 r=requests.post(SB+'/auth/v1/token?grant_type=password',headers={'apikey':KEY,'Content-Type':'application/json'},json={'email':account+'@mishainfotech.com','password':os.environ['CERT_V2_DEFAULT_PASSWORD']},timeout=30)
 if r.status_code!=200: print('sign-in failed',account,r.status_code); continue
 tok=r.json()['access_token']; h={'apikey':KEY,'Authorization':'Bearer '+tok,'Content-Type':'application/json'}
 for sector in sectors:
  t=time.perf_counter(); res=requests.post(SB+'/rest/v1/rpc/supervisory_dashboard_operational_summary',headers=h,json={'_sector_id':sector,'_regulator_id':None},timeout=60); dt=time.perf_counter()-t
  if res.status_code!=200: print('call failed',account,res.status_code,res.text[:120]); continue
  data=res.json(); out.append({'account':account,'sector_id':sector,'data':data})
  print(account,'sector',sector,'seconds',round(dt,3),'apps',data.get('applications'),'returns',data.get('returns',{}).get('total'))
json.dump(out,open('/tmp/m19finish/baseline.json','w'),sort_keys=True)
print('saved',len(out),'baseline results',hashlib.sha256(json.dumps(out,sort_keys=True).encode()).hexdigest())
