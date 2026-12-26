import api
from lib import *
AS=sql("select id from fp_assessments order by created_at desc limit 1"); IN=sql("select id from fp_individuals limit 1"); CM=sql("select id from fp_committees limit 1"); M=dict(x.split("|") for x in sql("select p.full_name,m.id from fp_committee_members m join profiles p on p.id=m.user_id").splitlines())
H=lambda: sql("select md5(coalesce((select string_agg(x::text,'' order by id) from fp_assessments x),'')||coalesce((select string_agg(x::text,'' order by id) from fp_committee_votes x),'')||coalesce((select string_agg(x::text,'' order by id) from fp_committee_members x),'')||(select count(*) from fp_determinations)||(select count(*) from fp_committees)||(select count(*) from fp_committee_recusals))")
def q(l,w,fn,a):
    h=H(); r=rpc(w,fn,a); m=(r[1].get('message') or str(r[1])) if isinstance(r[1],dict) else str(r[1]); print(f"{l:52} {str(w):26} {r[0]} changed={h!=H()} {m[:120]}")
V=lambda **k:{"_assessment_id":AS,"_vote":"approve","_justification":"Attempt for the refusal check","_proposed_conditions":None,**k}
D=lambda **k:{"_assessment_id":AS,"_individual_id":IN,"_outcome":"approved","_rationale":"Attempt for the refusal check",**k}
P=("A","sup","fp","app","m-readonly","fin","m-conduct","m-institution-a","h.marquis@qa.olras.invalid","fp-other","fp-sup-other",None)
def main():
    for w in P: q("vote without being a member",w,"fp_committee_cast_vote",V())
    q("vote: reject without a reason","comm","fp_committee_cast_vote",V(_vote="reject",_justification=None)); q("vote: conditional without a condition","comm","fp_committee_cast_vote",V(_vote="conditional")); q("vote: unknown choice","comm","fp_committee_cast_vote",V(_vote="maybe")); q("vote on an unknown case","comm","fp_committee_cast_vote",V(_assessment_id="00000000-0000-4000-8000-00000000dead"))
    for w in P+("comm","fp-sup","admin"): q("record the decision before anybody voted",w,"fp_record_committee_decision",{"_assessment_id":AS})
    for w in P+("comm",): q("record a determination",w,"fp_determination_record",D())
    q("determination without a reason","fp-sup","fp_determination_record",D(_rationale="ok")); q("determination: unknown outcome","fp-sup","fp_determination_record",D(_outcome="maybe")); q("override without a reason","fp-sup","fp_determination_record",D(_is_committee_override=True))
    for w in("A","comm","fp-other","fp-sup-other","m-readonly","fp"): q("add a committee member",w,"fp_committee_member_add",{"_committee_id":CM,"_user_id":uid(110),"_member_role":"member","_vote_weight":5})
    for w in("comm","fp","fp-sup-other"): q("change own vote weight",w,"fp_committee_member_set_weight",{"_member_id":M["Desmond Pierre"],"_vote_weight":9})
    q("remove the other member's vote","comm","fp_committee_recuse",{"_assessment_id":AS,"_reason":"Attempt for the refusal check","_member_id":M["Lucille Emmanuel"]})
    q("move the case on without the committee","fp","fp_assessment_set_status",{"_assessment_id":AS,"_status":"determined"}); q("close the undecided case","fp","fp_assessment_set_status",{"_assessment_id":AS,"_status":"closed"})
    print("stage:",sql("select status from fp_assessments order by created_at desc limit 1"))
main()
