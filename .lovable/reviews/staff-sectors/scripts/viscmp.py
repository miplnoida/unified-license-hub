import json,sys
a,b=json.load(open(sys.argv[1])),json.load(open(sys.argv[2]))
for w in a:
    for t in a[w]:
        x,y=a[w][t],b[w][t]
        if x==y: continue
        if isinstance(x,str) or isinstance(y,str): print(w,t,x if isinstance(x,str) else len(x),'->',y if isinstance(y,str) else len(y)); continue
        nm=lambda s:json.loads(s).get('name') or json.loads(s).get('license_number') or json.loads(s).get('display_name') or json.loads(s)['id'][:8]
        print(w,t,'lost',[nm(s) for s in x if s not in y],'gained',[nm(s) for s in y if s not in x])
