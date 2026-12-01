#!/usr/bin/env python3
"""Authoring helper: regenerates data/levels/quiet_garden.json from compact specs.
Edit the specs below or edit the JSON directly. Validate with tests/run_tests.gd."""
import json, random
random.seed(7)
# level spec: (id, type, containers[(id, rule_tag, label_key, symbol)], objects per container [item ids], pile_depth, tray, locks, rewards, hint)
CAT = {
 'plants': ('category:plant', 'container.plants', 'leaf'),
 'tools': ('category:tool', 'container.tools', 'cross'),
 'keepsakes': ('category:keepsake', 'container.keepsakes', 'star'),
 'stationery': ('category:stationery', 'container.stationery', 'line'),
 'wood': ('material:wood', 'container.wood', 'rings'),
 'paper': ('material:paper', 'container.paper', 'line'),
 'clay': ('material:clay', 'container.clay', 'dots'),
}
def L(i, typ, diff, conts, objs, depth=1, tray=0, locks=None, rewards=None, hint=None, tutorial=None):
    containers=[]
    allobjs=[]
    n=0
    for c in conts:
        tag,lab,sym=CAT[c]
        items=objs[c]
        cd={'id':c,'accepts':[tag],'capacity':len(items),'label_key':lab,'symbol':sym}
        if locks and c in locks: cd['locked_by']=locks[c]
        containers.append(cd)
        for it in items:
            n+=1; allobjs.append({'instance_id':'o%02d'%n,'item_id':it})
    return dict(id='garden_%03d'%i, page_id='quiet_garden', type=typ, difficulty=diff, containers=containers,
        objects=allobjs, depth=depth, tray=tray, rewards=rewards or [], hint_key=hint or 'hint.generic', tutorial=tutorial)
levels=[
 L(1,'basic_sort',1,['plants','tools','keepsakes'],{'plants':['tulip','fern'],'tools':['watering_can','trowel'],'keepsakes':['music_box','old_key']},
   rewards=[('item','seed_packet',2),('item','twig_bundle',2),('ink',None,5)],hint='hint.basic',tutorial='first_sort'),
 L(2,'basic_sort',1,['plants','tools','keepsakes'],{'plants':['sunflower','mushroom','tulip'],'tools':['rake','garden_gloves','trowel'],'keepsakes':['photo_frame','pebble_heart','old_key']},
   rewards=[('item','seed_packet',1),('item','paper_scraps',2),('ink',None,5)]),
 L(3,'basic_sort',2,['plants','tools','keepsakes','stationery'],{'plants':['fern','sunflower','tulip'],'tools':['watering_can','rake','trowel'],'keepsakes':['music_box','clay_bird','old_key'],'stationery':['postcard','notebook','stamp_sheet']},
   rewards=[('item','twig_bundle',2),('item','paper_scraps',1),('ink',None,6)]),
 L(4,'basic_sort',2,['wood','paper','clay'],{'wood':['rake','music_box','pencil'],'paper':['postcard','notebook','stamp_sheet'],'clay':['clay_pot','pebble_heart','clay_bird']},
   rewards=[('item','seed_packet',2),('item','twig_bundle',1),('ink',None,6)],hint='hint.material'),
 L(5,'basic_sort',2,['plants','tools','keepsakes','stationery'],{'plants':['mushroom','fern','sunflower'],'tools':['garden_gloves','trowel','watering_can'],'keepsakes':['photo_frame','pebble_heart','music_box'],'stationery':['pencil','postcard','notebook']},
   rewards=[('item','paper_scraps',1),('item','twig_bundle',2),('item','seed_packet',1),('ink',None,7)]),
 L(6,'stack_sort',3,['plants','tools','keepsakes'],{'plants':['tulip','fern','mushroom'],'tools':['rake','trowel','watering_can'],'keepsakes':['old_key','music_box','clay_bird']},depth=3,
   rewards=[('item','seed_packet',1),('item','twig_bundle',2),('ink',None,8)],hint='hint.stack',tutorial='first_stack'),
 L(7,'stack_sort',3,['plants','tools','keepsakes','stationery'],{'plants':['sunflower','tulip','fern'],'tools':['garden_gloves','rake','trowel'],'keepsakes':['photo_frame','pebble_heart','old_key'],'stationery':['postcard','notebook','stamp_sheet']},depth=3,
   rewards=[('item','paper_scraps',2),('item','twig_bundle',1),('ink',None,8)]),
 L(8,'stack_sort',3,['wood','paper','clay'],{'wood':['rake','pencil','photo_frame'],'paper':['postcard','stamp_sheet','notebook'],'clay':['clay_pot','pebble_heart','clay_bird']},depth=3,
   rewards=[('item','seed_packet',1),('item','paper_scraps',1),('item','twig_bundle',1),('ink',None,9)],hint='hint.material'),
 L(9,'limited_tray',4,['plants','tools','keepsakes'],{'plants':['tulip','fern','mushroom'],'tools':['rake','trowel','watering_can'],'keepsakes':['old_key','music_box','clay_bird']},depth=3,tray=2,locks={'keepsakes':'plants'},
   rewards=[('item','seed_packet',2),('item','twig_bundle',2),('item','paper_scraps',1),('ink',None,10)],hint='hint.tray',tutorial='first_tray'),
 L(10,'limited_tray',4,['plants','tools','keepsakes','stationery'],{'plants':['sunflower','tulip','fern'],'tools':['garden_gloves','rake','trowel'],'keepsakes':['photo_frame','pebble_heart','old_key'],'stationery':['postcard','notebook','stamp_sheet']},depth=3,tray=2,locks={'tools':'plants','stationery':'tools'},
   rewards=[('item','seed_packet',1),('item','twig_bundle',1),('item','paper_scraps',1),('ink',None,15)],hint='hint.tray'),
]
for lv in levels:
    objs=lv['objects']; random.shuffle(objs)
    d=lv['depth']; piles=[]
    if d==1:
        piles=[[o['instance_id']] for o in objs]
    else:
        npiles=(len(objs)+d-1)//d
        piles=[[] for _ in range(npiles)]
        for i,o in enumerate(objs): piles[i%npiles].append(o['instance_id'])
    lv['piles']=piles
    del lv['depth']
    n=len(objs)
    extra = 4 if lv['tray'] else 0
    lv['stamps']={'two': n+4+extra, 'three': n+1+extra}
    lv['rewards']=[({'type':t,'id':i,'amount':a} if i else {'type':t,'amount':a}) for t,i,a in lv['rewards']]
    if lv['tutorial'] is None: del lv['tutorial']
json.dump({'page_id':'quiet_garden','levels':levels}, open('data/levels/quiet_garden.json','w'), indent=1)
print('wrote', len(levels))
