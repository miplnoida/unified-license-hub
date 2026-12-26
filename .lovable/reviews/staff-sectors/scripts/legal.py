from lib import *
for k,t in (("terms_conditions","Terms & Conditions"),("privacy_policy","Privacy Policy")):
    s,r=rpc("admin","content_page_save_draft",{"_page_key":k,"_title":t,"_content_html":f"<p>{t} for applicants to the Authority. Information is used only to assess the application.</p>"}); print(s,str(r)[:200])
    if s==200:
        vid=r if isinstance(r,str) else (r.get("id") or r.get("version_id")) if isinstance(r,dict) else r[0]["id"]; print(rpc("admin","content_page_publish",{"_version_id":vid})[0])
