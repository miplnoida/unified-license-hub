from api import *
C=sql("select id from conduct_investigations i where licensee_id='00000000-0000-4000-8000-0000000014b1'"); E=sql("select id from enforcement_actions limit 1"); F=sql("select id from fp_assessments limit 1"); P=sql("select id from prudential_actions limit 1"); K=sql("select id from complaints limit 1"); A=sql("select id from applications where application_number='APP-2026-000006'")
for w in ("m-conduct","m-conduct-other","m-supervisor","fp","fp-sup-other","A","admin","m-institution-a"):
    print(w,{t:rpc(w,"can_view_communications",{"_object_type":t,"_object_id":i})[1] for t,i in (("conduct_investigation",C),("enforcement_action",E),("fp_assessment",F),("prudential_action",P),("complaint",K),("application",A)) if i})
print("timeline of another institution's application, read by an institution user:",rpc("m-institution-a","communication_timeline",{"_object_type":"application","_object_id":A})[0:2].__repr__()[:300])
