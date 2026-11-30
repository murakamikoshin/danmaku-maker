#!/usr/bin/env python3
"""公開中の世界のステージを、人気順(いいねの多い順)で読んで world_popular.json に保存する。
アプリがログインなしで読んでいるのと同じ公開データ。作者の ID など、画面に出さない項目は保存しない。
  python3 fetch_world.py [件数]
"""
import json, sys, urllib.request
n = int(sys.argv[1]) if len(sys.argv) > 1 else 14
q = {"structuredQuery": {"from": [{"collectionId": "stages"}],
     "where": {"fieldFilter": {"field": {"fieldPath": "status"}, "op": "EQUAL", "value": {"stringValue": "published"}}},
     "orderBy": [{"field": {"fieldPath": "likes"}, "direction": "DESCENDING"}], "limit": n}}
req = urllib.request.Request('https://firestore.googleapis.com/v1/projects/danmaku-maker/databases/(default)/documents:runQuery',
                             data=json.dumps(q).encode(), headers={'Content-Type': 'application/json'})
raw = json.load(urllib.request.urlopen(req, timeout=30))
def conv(v):
    for k in ('stringValue', 'doubleValue', 'booleanValue', 'timestampValue'):
        if k in v: return v[k]
    if 'integerValue' in v: return int(v['integerValue'])
    if 'arrayValue' in v: return [conv(x) for x in v['arrayValue'].get('values', [])]
    if 'mapValue' in v: return {k: conv(x) for k, x in v['mapValue'].get('fields', {}).items()}
    return None
DROP = {'authorUid', 'nameKeys', 'clip', 'ogImagePath', 'reports', 'trendUpdatedAt'}
out = []
for row in raw:
    if 'document' not in row: continue
    d = row['document']; f = {k: conv(v) for k, v in d['fields'].items() if k not in DROP}; f['id'] = d['name'].split('/')[-1]; out.append(f)
json.dump(out, open('world_popular.json', 'w', encoding='utf-8'), ensure_ascii=False)
for f in out: print(f['id'], f.get('name'), '|', f.get('authorName'), '|', f.get('mode'), 'いいね', f.get('likes'))
