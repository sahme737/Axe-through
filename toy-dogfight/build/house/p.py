import json;d=json.load(open('default.project.json'));d['tree'].pop('ReplicatedFirst');json.dump(d,open('house.project.json','w'))
