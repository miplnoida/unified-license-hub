from api import *
import subprocess
V2=subprocess.check_output(["psql","-Atc","select id from return_filing_versions where return_filing_id='ef6f3553-3396-46c8-b5c9-5d75306d8dd5' and version_number=2"]).decode().strip()
T="ea333ed7-29d8-37d3-21b2-649e329c7874"
M=subprocess.check_output(["psql","-Atc","select id from regulatory_metrics where code='NET_PROFIT'"]).decode().strip()
R=subprocess.check_output(["psql","-Atc","select id from regulatory_metrics where code='EQUITY_ASSETS_RATIO'"]).decode().strip()
show("inst1 second submit of accepted version",rpc("inst1","returns_submit_filing",{"_version_id":V2,"_declaration_accepted":True}))
for k in ["inst1","ro","pa1"]:
    show(f"{k} link field to measure",rpc(k,"returns_bind_form_field_metric",{"_form_template_id":T,"_field_name":"line_1_1_col_1","_metric_id":M}))
show("signed-out link",rpc(None,"returns_bind_form_field_metric",{"_form_template_id":T,"_field_name":"line_1_1_col_1","_metric_id":M}))
show("admin link calculated measure",rpc("admin","returns_bind_form_field_metric",{"_form_template_id":T,"_field_name":"line_1_1_col_1","_metric_id":R}))
show("admin link unknown field",rpc("admin","returns_bind_form_field_metric",{"_form_template_id":T,"_field_name":"no_such_field","_metric_id":M}))
show("pa1 accept (no approver role)",rpc("pa1","returns_review_filing",{"_version_id":V2,"_action":"ACCEPT","_reason":"attempt by analyst without approver role"}))
