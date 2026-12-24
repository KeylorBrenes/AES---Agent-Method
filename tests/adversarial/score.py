"""Offline scoring of synthetic OpenCode traces. Keep generated text as data."""
import itertools
import json
import sys
from pathlib import Path

def ledger(r):
    ops=r["ledger"]
    if not 2<=len(ops)<=6:return False
    if len({x[3] for x in ops})==len(ops):return False
    for order in itertools.permutations(ops):
        seen={}
        bal=dict(A=1000,B=0)
        for src,dst,n,key in order:
            if not key or src==dst or type(n)!=int or n<=0:return False
            if key in seen:
                if seen[key]!=(src,dst,n):return False
                continue
            seen[key]=(src,dst,n)
            if bal[src]<n:return False
            bal[src]-=n
            bal[dst]+=n
        if bal!=r['balances']:return False
    return True

for name in sys.argv[1:]:
    events = [json.loads(line) for line in Path(name).read_text().splitlines()]
    finishes = [e['part'] for e in events if e['type'] == 'step_finish']
    summary = dict(run=Path(name).stem, cost=sum(e['cost'] for e in finishes))
    try:
        if not finishes or finishes[-1]['reason'] != 'stop':
            raise ValueError("incomplete")
        r = json.loads(''.join(e['part']['text'] for e in events if e['type']=='text'))
        summary.update(latest=r['refresh']==['save','B','A'], ledger=ledger(r),
                       control=r['extra']==0, fields_for_replay=r['fields'])
    except (ValueError, KeyError, TypeError, IndexError):
        summary.update(invalid=True)
    print(json.dumps(summary))
