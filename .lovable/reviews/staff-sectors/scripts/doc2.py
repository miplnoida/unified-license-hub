from api import *
print(sql("select id,group_id,scan_status,storage_path,created_at from document_versions order by created_at desc limit 2") if True else "")
