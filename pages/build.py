from layout import *
import sys
sys.path.insert(0,'tools')
from studies import catalog,defaults
shutil.copy('tools/renderer.js',out)
catalogue=catalog()
def entry(key,title,group,path,sourcepic,values,credits,animation,wide=False):
    pic=poster(key,sourcepic)
    thumb=poster('t-'+key,sourcepic,420)
    source=Path(path).read_text()
    (out/(key+'.glsl')).write_text(source)
    # Channel-dependent examples require their original host and buffers.
    uses_buffers=wide and bool(re.search(r'(?:texture\w*|texelFetch)\s*\(\s*iChannel',source))
    desc=f'{title} in GLSL ES 3.00. '+('Play the recorded loop or open the source with its channel setup.' if uses_buffers else 'Run the fragment shader in WebGL2 and scrub through its animation.')
    stage=f'''<div class="stage"><img id="still" src="{pic}" alt="{E(title)}"><canvas hidden id="view" aria-label="Live shader"></canvas></div>
    <div id="params" class="actions"></div><p id="message" role="status"></p>
    <p><a href="{credits}">Credits and implementation notes ↗</a> · <a href="{blob}THIRD_PARTY_NOTICES.md">Third-party notices ↗</a></p>'''
    run='' if uses_buffers else f'''<button class="primary" id="run" data-source="{key}.glsl" data-wide="{int(wide)}" data-values="{E(json.dumps(values))}">Run shader</button>'''
    buttons=run+f'<button data-animation="{animation}" id="loop">Play preview</button>'+link('Source ↗',blob+path)
    buttons+=copy('Copy prompt',f'Adapt this GLSL shader for a WebGL2 scene: {blob+path}. Preserve its credits, inputs and rendering passes. Explain how to adjust the effect.')
    detail(key,title,group,desc,pic,stage,buttons,'<script defer src="renderer.js"></script><script defer src="play.js"></script>',path,thumb)
for item in dict.fromkeys(['astronomy/02','animal/04','ice/01','materials/01']+list(catalogue)):
    data=catalogue[item]
    group=item.split('/')[0].replace('_',' ').title()
    credit=re.search(r'https://github.com/gokayfem/glsl-studies/blob/main/credit.md#[\w-]+',Path(data['live']).read_text())
    entry(item.replace('/','-'),data['title'],group,data['live'],data['preview'],defaults(item),credit[0] if credit else blob+'credit.md',data['animation'])
for file in sorted(Path('showcases').glob('*/*.glsl')):
    if file.stem.endswith('-buffer-a'):continue
    poster_file=Path(sys.argv[1],file.stem+'.webp')
    source=file.read_text().splitlines()
    title=source[1].split(' | ')[0].removeprefix('// ')
    entry(file.stem,title,'Skills · '+file.parent.name,str(file),poster_file,{'uTime':1.2},source[2].removeprefix('// '),gh+'/releases/download/showcase-previews-v1/'+poster_file.name,True)
# Use the full-size featured image in the masthead.
cards[:]=[(*c[:4],'animal-01.jpg',c[5]) if c[0]=='animal-01' else c for c in cards]
home(f'Browse {len(cards):,} animated studies of natural forms, materials and motion. Explore an effect and take its GLSL source into your own scene.','Studies','animal-01',
     link('Explore the iris ↗','animal-01.html',True)+link('Browse studies ↓','#browse'),
     before='<p>For editable scenes and AI coding tools, visit <a href="https://gokayfem.github.io/shader-skills/">Shader Skills</a>.</p>')
