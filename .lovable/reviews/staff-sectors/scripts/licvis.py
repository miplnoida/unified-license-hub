import sys,json; sys.path.insert(0,'/tmp/ss')
from lib import sql
r=sql("select p.email||'|'||(select count(*) from unnest(license_scope_ids(p.id)))||'|'||(select count(*) from licenses l where license_case_in_scope(p.id,l.id)) from profiles p where email like '%qa.olras.invalid' or email='demo@example.com' order by 1").splitlines(); json.dump(r,open(sys.argv[1],'w'))
