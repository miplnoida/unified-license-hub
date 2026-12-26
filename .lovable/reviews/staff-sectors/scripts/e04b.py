exec(open('/tmp/ss/e04.py').read().split('for w in("sup"')[0])
# the tier notice is sent once per workflow, so it is sent again here with the same content, plus a return and a complaint
D=lambda t,i,k="workflow.sla_escalation",p={}: fn("dispatch-notification-event",{"event_key":k,"entity_type":t,"entity_id":i,"payload":{"tier":1,"process_type":t,"stage_name":"Review","overdue_days":0.2,"recipients":"assigned_officer, team_lead","workflow_instance_id":sql("select gen_random_uuid()"),**p}})
RF=sql("select id from return_filings where filing_reference like 'FIL-2026-000001%'"); C=sql("select id from complaints order by created_at desc limit 1")
for t,i in (("application",AP),("return_filing",RF),("complaint",C)):
    t0=sql("select now()"); print(t,D(t,i)); time.sleep(1); print("   told:",sql(f"select string_agg(distinct p.email,', ') from notifications n join profiles p on p.id=n.user_id where n.created_at>'{t0}' and n.title ~* 'escal'"))
print("step escalation (Licensing Supervisor, "+sql(f"select metadata->>'recipient_count' from sla_stage_events where stage_instance_id='{ST}' and metadata->>'kind'='step'")+" named), told:",sql("select string_agg(distinct p.email,', ') from notifications n join profiles p on p.id=n.user_id where n.title ~* 'Escalated'"))
