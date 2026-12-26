from o1 import *
async def main(b):
    n=int(sys.argv[1]); c,p=await login(b,"app"); await act(p,n,"Approve","All criteria met: articles, registered name and fee verified. Licence approved.",f"T04-05-A-approved-{n}"); print(sql(f"select l.license_number,l.status,l.valid_from,l.valid_until,l.regulator_id,(select name from licensees x where x.id=l.holder_id),(select string_agg(task_key||':'||status,',') from licensing_provisioning_outbox o where o.application_id=l.application_id) from licenses l where application_id='{APP[n]}'"))
run(main)
