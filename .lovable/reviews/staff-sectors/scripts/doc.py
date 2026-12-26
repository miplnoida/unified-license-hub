from api import *
X=open("/tmp/ss/exam_url").read().split("/")[-1]
print(sql(f"select id,response_document_ids from examination_data_requests where examination_id='{X}' and response is not null") if False else "")
print(sql("select to_jsonb(d) - 'metadata' from documents d order by created_at desc limit 1") if sql("select to_regclass('public.documents')") else "no documents table")
