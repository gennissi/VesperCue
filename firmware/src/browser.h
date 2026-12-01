#pragma once
const char PAGE[] PROGMEM = R"HTML(
<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Church DMX</title><style>
body{font:17px system-ui;background:#12151b;color:#f3f5fa;margin:24px auto;padding:0 18px;max-width:560px}
h1{font-size:27px}button,input{font:inherit}button{padding:12px;border:0;border-radius:8px;background:#334358;color:white;cursor:pointer}
#blackout{background:#b32936;width:100%;margin:20px 0}label{display:block;margin:18px 0}input[type=range]{width:100%;margin:12px 0;accent-color:#fc562c}
input[type=number]{width:80px;padding:8px}output{float:right}#status{min-height:24px;color:#b7c9e5}
</style></head><body><h1>Church DMX</h1>
<p>Adjust channels using your light’s DMX channel chart.</p>
<form id="select"><label>First channel <input id="first" type="number" min="1" max="505" value="1"></label><button>Load channels</button></form>
<button id="blackout">Blackout all channels</button><div id="channels"></div><p id="status" role="status"></p>
<script>
const panel=document.querySelector('#channels');
const status=document.querySelector('#status');
let busy=false, boot='', previous='';
let blackoutPending=false;
const pending=new Map();
function feedback(text){status.textContent=text;}
async function request(path,body){
  const options=body?{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams(body)}:{};
  const controller=new AbortController();
  const timeout=setTimeout(()=>controller.abort(),4000);
  try{
    const response=await fetch(path,{...options,signal:controller.signal,cache:'no-store'});
    if(!response.ok)throw new Error('Request failed');
    return await response.json();
  }finally{clearTimeout(timeout);}
}
async function load(){
  if(busy||pending.size||blackoutPending){feedback('Wait for changes to finish.');return;}
  busy=true;
  try{
    const first=Number(document.querySelector('#first').value);
    const data=await request('/api/channels?first='+first);
    boot=data.boot; previous=data.last;
    panel.replaceChildren();
    data.values.forEach((value,index)=>{
      const channel=data.first+index;
      const label=document.createElement('label');
      label.append('Channel '+channel);
      const output=document.createElement('output');output.value=value;label.append(output);
      const slider=document.createElement('input');slider.type='range';slider.min=0;slider.max=255;slider.value=value;
      slider.addEventListener('input',()=>{output.value=slider.value;pending.set(channel,slider.value);});
      label.append(slider);panel.append(label);
    });
    feedback('Connected');
  }catch(error){feedback('Connection failed. Reconnect to Church-DMX and reload.');}
  finally{busy=false;}
}
async function flush(){
  if(busy)return;
  if(!blackoutPending&&!pending.size)return;
  busy=true;
  const blackout=blackoutPending;
  const entry=blackout?null:pending.entries().next().value;
  if(entry)pending.delete(entry[0]);
  try{
    const reply=await request(blackout?'/api/blackout':'/api/channel',blackout?{all:1,boot,previous}:{channel:entry[0],value:entry[1],boot,previous});
    previous=reply.last;
    if(blackout){blackoutPending=false;feedback('All channels set to zero');}
    else feedback('Channel '+entry[0]+' sent');
  }catch(error){
    pending.clear(); blackoutPending=false; panel.replaceChildren();
    feedback('Controller state changed or connection lost. Load channels again.');
  }finally{busy=false;}
}
document.querySelector('#select').addEventListener('submit',event=>{event.preventDefault();load();});
document.querySelector('#blackout').addEventListener('click',()=>{
  pending.clear();blackoutPending=true;
  panel.querySelectorAll('input').forEach(input=>input.value=0);
  panel.querySelectorAll('output').forEach(output=>output.value=0);
});
setInterval(flush,100);load();
</script></body></html>
)HTML";

