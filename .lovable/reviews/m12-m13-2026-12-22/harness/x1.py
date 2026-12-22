from ex import *
import ex
E=ex.setexam("exam_c")
async def main(b):
    _,p1=await login(b,"ex1")
    p=await show(p1,E,"Current step",2500)
    print("TABS:",await p1.get_by_role("tab").all_inner_texts())
    _,oos=await login(b,"oos")
    eid=E.split("/")[-1]
    for t in ["examination_data_requests","examination_team_members","examination_scoping","examination_workpapers","examination_findings","examination_exit_meetings","examination_reports"]:
        print("oos",t,(await api(oos,"GET",f"/rest/v1/{t}?select=id&examination_id=eq.{eid}"))[:2])
asyncio.run(run(main))
