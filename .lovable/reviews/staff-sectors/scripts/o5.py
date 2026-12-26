from o1 import *
from reg import mail
FN="/functions/v1/perform-workflow-action"
def inst(n): return sql(f"select i.id||'|'||i.current_step_id from workflow_instances i where entity_id='{APP[n]}' order by created_at desc limit 1").split("|")
def tryact(who,n,action="approve"):
    i,s=inst(n); before=sql(f"select status,updated_at from applications where id='{APP[n]}'"); r=rest(who,"POST",FN,{"application_id":APP[n],"instance_id":i,"step_id":s,"action_type":action,"comments":"Authority check"}); after=sql(f"select status,updated_at from applications where id='{APP[n]}'")
    print("REFUSAL",who or "signed-out",f"{action} APP-{n}:",r[0],json.dumps(r[1])[:190],"| unchanged:",before==after)
async def main(b):
    for w in ("A","C","B","ro","app","other","fin","sup","struct","admin"): c,_=await login(b,w); await c.close()
    c,_=await login(b,mail("r1")); await c.close()
    tryact("A",4); tryact("app",2); tryact("B",2); tryact("ro",2); tryact("C",3); tryact("other",2); tryact("h.marquis@qa.olras.invalid".replace("@","_").replace(".","_") if False else "fin",2); tryact(None,2)
    c,p=await login(b,"app"); await act(p,4,"Send Back","The correction requested by the officer has not been received yet.","T19-02-sendback")
    c,p=await login(b,"A"); await act(p,4,"Return for Correction","Please give the full registered name of the bank, including the word Limited.","T04-03-A-returned")
run(main)
