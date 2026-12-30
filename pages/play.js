const run=el('run'),loop=el('loop'),img=el('still'),poster=img.src,canvas=el('view'),bar=el('params')
let playing=false,frame
loop.onclick=()=>{
 const start=img.src===poster
 img.src=start?loop.dataset.animation:poster
 loop.textContent=start?'Stop preview':'Play preview'
}
img.onerror=()=>{img.onerror=null;img.src=poster;el('message').textContent='Recorded preview unavailable.'}
if(run)run.onclick=async()=>{
 run.disabled=true
 try{
  const r=await fetch(run.dataset.source)
  if(!r.ok)throw Error('Source unavailable.')
  const renderer=new StudyRenderer(canvas)
  renderer.load(await r.text())
  const values=JSON.parse(run.dataset.values),url=new URL(location.href),wide=+run.dataset.wide
  let w=480,previous=0
  const inputs={}
  function draw(){
   const h=w*(wide?9/16:3/4)
   renderer.draw(w,h,{...values,uLoop:1,iResolution:[w,h,1],iTime:values.uTime,iTimeDelta:1/30,iFrameRate:30,iFrame:Math.floor(values.uTime*30)})
  }
  function tick(t){
   frame=requestAnimationFrame(tick)
   if(document.hidden||t-previous<40)return
   values.uTime=(values.uTime+Math.min(.1,(t-previous)/1000))%3
   if(inputs.uTime)inputs.uTime.value=values.uTime
   previous=t;draw()
  }
  function play(on){
   playing=on;run.textContent=on?'Pause':'Play';cancelAnimationFrame(frame)
   if(on){previous=performance.now();frame=requestAnimationFrame(tick)}
  }
  function add(key,label,options){
   if(!renderer.uniforms.has(key)&&!(wide&&key==='uTime')&&key!=='resolution')return
   const wrap=document.createElement('label'),input=document.createElement(options?'select':'input')
   wrap.textContent=label+' ';wrap.append(input);bar.append(wrap);inputs[key]=input
   if(options)options.forEach((x,i)=>input.add(new Option(x,i)))
   else{input.type='range';input.min=key==='uPressure'?-1:0;input.max=key==='uTime'?3:1;input.step=.01}
   input.value=url.searchParams.get(key)??values[key]??0
   if(options&&input.selectedIndex<0)input.selectedIndex=0
   function update(){
    if(key==='resolution')w=[480,768,1024][input.selectedIndex]
    else values[key]=Number(input.value)
   }
   update()
   input.oninput=()=>{if(key==='uTime')play(false);update();draw()}
  }
  add('resolution','Width',['480 px','768 px','1024 px'])
  add('uTime','Time (s)')
  add('uLightMode','Light',['Studio','Neutral','Grazing','Backlit'])
  add('uCamMode','Camera',['Hero','Macro'])
  if(run.dataset.source.startsWith('terrain')){add('uView','Camera',['Hero','Close','Reverse']);add('uLight','Sun',['Default','Sun 1','Sun 2'])}
  if(run.dataset.source.startsWith('sculpt'))add('uView','Camera',['Hero','Grazing','Cutaway','Close'])
  add('uLightPreset','Light',['Hero','Front','Grazing','Backlit'])
  add('uDilation','Pupil');add('uOpen','Open');add('uPressure','Pressure')
  draw()
  if(renderer.gl.getError())throw Error('This device could not render the shader.')
  window.shareURL=()=>{
   const u=new URL(location.pathname,location.origin)
   for(const [key,input] of Object.entries(inputs))u.searchParams.set(key,input.value)
   return u.href
  }
  img.src=poster;loop.hidden=img.hidden=true;canvas.hidden=false
  run.onclick=()=>play(!playing)
  play(!url.searchParams.has('uTime')&&!matchMedia('(prefers-reduced-motion:reduce)').matches)
  el('message').textContent='The live player loops over three seconds. Shared settings apply when you run the shader.'
  el('share').textContent='Share settings'
 }catch(error){bar.replaceChildren();el('message').textContent=error.message+' Try the recorded preview.'}
 finally{run.disabled=false}
}

if(run){
 run.disabled=false
 if(new URL(location.href).searchParams.has('resolution'))run.textContent='Run shared settings'
}
