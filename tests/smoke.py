import os
import json,sys,urllib.request,urllib.error
def call(path,data=None):
    req=urllib.request.Request('http://127.0.0.1:'+os.environ['DESK_PORT']+'/'+path,json.dumps(data).encode() if data else None,{'Content-Type':'application/json'})
    with urllib.request.urlopen(req,timeout=4) as r:
        return json.load(r)
assert call('ready')['version']==sys.argv[1]
try:
    call('cases',{'title':'','severity':'High'})
except urllib.error.HTTPError as e:
    assert e.code==400
else:
    raise AssertionError
i=call('cases',{'title':'[CI] Synthetic alert','severity':'Low'})['id']
for status in ['Investigating','Resolved']:
    assert call('cases',{'id':i,'status':status})['status']==status
assert any(r['id']==i and r['status']=='Resolved' for r in call('cases'))
assert any(r['message']==f'#{i} → Resolved' for r in call('events'))
print('Smoke passed')
