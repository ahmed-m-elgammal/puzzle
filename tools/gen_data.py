#!/usr/bin/env python3
"""Authoring helper: writes the static content JSON (items, chains, projects, residents, decorations, theme, audio)."""
import json
def W(p,o): json.dump(o,open(p,'w'),indent=1,ensure_ascii=False)
S=lambda id,shape,color,cat,mat: dict(id=id,name_key='item.%s.name'%id,shape=shape,color=color,tags=['category:'+cat,'material:'+mat,'theme:garden'],kind='sortable')
items=[
 S('tulip','flower','rose','plant','none'),S('fern','leaf','leaf','plant','none'),S('sunflower','flower','sun','plant','none'),S('mushroom','mushroom','clay','plant','none'),
 S('watering_can','can','sky','tool','metal'),S('trowel','blade','pencil','tool','metal'),S('rake','rake','wood','tool','wood'),S('garden_gloves','gloves','rose','tool','cloth'),
 S('music_box','box','wood','keepsake','wood'),S('pebble_heart','heart','clay','keepsake','clay'),S('old_key','key','sun','keepsake','metal'),S('photo_frame','frame','wood','keepsake','wood'),S('clay_bird','bird','clay','keepsake','clay'),
 S('postcard','card','sky','stationery','paper'),S('notebook','book','leaf','stationery','paper'),S('stamp_sheet','stamp','rose','stationery','paper'),S('pencil','pencil','sun','stationery','wood'),S('clay_pot','pot','clay','tool','clay'),
]
def M(id,shape,color,chain,tier): return dict(id=id,name_key='item.%s.name'%id,shape=shape,color=color,tags=['category:crafted','theme:garden'],kind='merge',merge_chain_id=chain,merge_tier=tier)
chains=[('seeds',[('seed_packet','packet','leaf'),('sprout_pot','sprout','leaf'),('flower_pot','flowerpot','rose'),('garden_basket','basket','wood')]),
 ('wood',[('twig_bundle','twigs','wood'),('plank_stack','planks','wood'),('small_stool','stool','wood'),('garden_bench','bench','wood')]),
 ('paper',[('paper_scraps','scraps','pencil'),('folded_note','folded','sky'),('sketch_map','scroll','sun'),('illustrated_sign','sign','clay')])]
ch=[]
for cid,tiers in chains:
    ch.append(dict(id=cid,name_key='chain.%s.name'%cid,merge_rule='two_identical_to_next_tier',tiers=[dict(tier=i+1,item_id=t[0]) for i,t in enumerate(tiers)]))
    for i,t in enumerate(tiers): items.append(M(t[0],t[1],t[2],cid,i+1))
W('data/items.json',{'items':items}); W('data/chains.json',{'chains':ch})
projects=[
 dict(id='garden_path_project',page_id='quiet_garden',title_key='project.garden_path.title',desc_key='project.garden_path.desc',node='path',
  requirements=[dict(item_id='sprout_pot',amount=1),dict(item_id='plank_stack',amount=1)],prerequisites=[],
  rewards=[dict(type='ink',amount=10),dict(type='decoration',id='pinwheel')],resident='wren',reaction_key='dialog.wren.path'),
 dict(id='greenhouse_roof_project',page_id='quiet_garden',title_key='project.greenhouse.title',desc_key='project.greenhouse.desc',node='greenhouse',
  requirements=[dict(item_id='flower_pot',amount=1),dict(item_id='plank_stack',amount=2)],prerequisites=['garden_path_project'],
  rewards=[dict(type='ink',amount=15),dict(type='decoration',id='flower_tub')],resident='bramble',reaction_key='dialog.bramble.greenhouse'),
 dict(id='garden_bench_project',page_id='quiet_garden',title_key='project.bench.title',desc_key='project.bench.desc',node='bench',
  requirements=[dict(item_id='small_stool',amount=1),dict(item_id='sketch_map',amount=1)],prerequisites=['greenhouse_roof_project'],
  rewards=[dict(type='ink',amount=20),dict(type='decoration',id='lantern'),dict(type='keepsake',id='garden_keepsake')],resident='pip',reaction_key='dialog.pip.bench'),
]
W('data/projects.json',{'projects':projects})
W('data/residents.json',{'residents':[
 dict(id='pip',name_key='resident.pip.name',color='ink',lines=['dialog.pip.welcome'],reacts_to=['garden_bench_project']),
 dict(id='wren',name_key='resident.wren.name',color='sky',lines=['dialog.wren.intro'],reacts_to=['garden_path_project']),
 dict(id='bramble',name_key='resident.bramble.name',color='clay',lines=['dialog.bramble.intro'],reacts_to=['greenhouse_roof_project'])]})
W('data/decorations.json',{'zones':[dict(id='garden_bed',page_id='quiet_garden',label_key='zone.garden_bed',slots=[dict(id='s1',pos=[0.18,0.80]),dict(id='s2',pos=[0.32,0.86]),dict(id='s3',pos=[0.46,0.80]),dict(id='s4',pos=[0.60,0.86])])],
 'decorations':[dict(id='pinwheel',name_key='deco.pinwheel',shape='pinwheel',color='rose'),dict(id='flower_tub',name_key='deco.flower_tub',shape='tub',color='sun'),dict(id='lantern',name_key='deco.lantern',shape='lantern',color='sky')]})
W('data/pages.json',{'pages':[dict(id='quiet_garden',name_key='page.quiet_garden',available=True,level_file='levels/quiet_garden.json',projects=[p['id'] for p in projects],keepsake='garden_keepsake'),
 dict(id='buttonbrook_market',name_key='page.buttonbrook_market',available=False)]})
W('data/theme.json',{'colors':dict(paper='#f6efdf',paper_dark='#e8dcc2',card='#fffaf0',ink='#2b2a33',pencil='#8a8578',leaf='#7fb069',leaf_dark='#4f8a4b',clay='#d98e6c',wood='#b98a5a',sky='#a9d4e8',sun='#f2c14e',rose='#e58c9a',success='#5aa469',warn='#e0a030',invalid='#d46a6a',disabled='#b9b3a3',highlight='#ffe08a',shadow='#2b2a331f'),
 'line_width':4.0,'wobble':1.6,'radius':18,'spacing':[8,16,24,40],'font_sizes':dict(small=26,body=32,title=48,huge=72),
 'anim':dict(snap=0.18,merge=0.28,restore=0.9,fade=0.2)})
W('data/audio_events.json',{'events':dict(select=dict(f=520,d=0.06,v=0.35),place=dict(f=330,d=0.12,v=0.5,glide=-60),invalid=dict(f=180,d=0.1,v=0.25),reveal=dict(f=660,d=0.18,v=0.4,glide=200),merge=dict(f=440,d=0.3,v=0.5,glide=330),discover=dict(f=784,d=0.4,v=0.45,glide=240),restore=dict(f=392,d=0.7,v=0.5,glide=392),complete=dict(f=523,d=0.6,v=0.5,glide=260),button=dict(f=600,d=0.04,v=0.3))})
