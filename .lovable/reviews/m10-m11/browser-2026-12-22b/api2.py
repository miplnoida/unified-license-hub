from api import _req, token
import json
def rj(key,fn,args):
    return _req("/rest/v1/rpc/"+fn,args,token(key) if key else None)
