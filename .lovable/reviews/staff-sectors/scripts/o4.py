from o1 import *
async def main(b):
    c,p=await login(b,"sup")
    from q1 import APP as Q, assign
    pass
    before=sql(f"select applicant_id,entity_id,regulator_id,workflow_id,form_version_id,data->>'sector_id',data->>'category_id' from applications where id='{APP[2]}'"); fee=sql(f"select count(*),max(updated_at)::text,string_agg(status,',') from fee_assessments where application_id='{APP[2]}'")
    await assign(p,2,"Avery","-reassign"); await assign(p,2,"Caleb","-back"); after=sql(f"select applicant_id,entity_id,regulator_id,workflow_id,form_version_id,data->>'sector_id',data->>'category_id' from applications where id='{APP[2]}'")
    print("S17/S18 unchanged:",before==after,fee==sql(f"select count(*),max(updated_at)::text,string_agg(status,',') from fee_assessments where application_id='{APP[2]}'"),before)
    c,p=await login(b,"A"); await act(p,4,"Return for Correction","Please give the full registered name of the bank, including the word Limited.","T04-03-A-returned")
run(main)
