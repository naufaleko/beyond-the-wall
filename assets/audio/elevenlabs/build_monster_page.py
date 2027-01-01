"""Write monsters.html: every monster sound on one offline page, grouped by species."""
import base64
import json
import os

from build_monsters import CLEAN, EVENTS, HERE, SPECIES

NAMES = {"StalkerHound": "Stalker Hound", "NocturnalAlphaHound": "Nocturnal Alpha Hound", "RukoLurker": "Ruko Lurker",
         "ArmoredBehemoth": "Armored Behemoth", "CiliwungCrawler": "Ciliwung Crawler", "WendigoWalker": "Wendigo Walker",
         "CinderGoliath": "Cinder Goliath"}
LABELS = {"Roar": "Raungan", "Attack": "Serang", "Charge": "Seruduk", "Spit": "Ludah", "Strike": "Hantam", "Hurt": "Kesakitan",
          "Death": "Mati", "Idle": "Idle", "Step": "Langkah"}
PAGE = """<!DOCTYPE html><html lang="id"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Suara monster</title><style>
*{box-sizing:border-box}body{margin:0;background:#171a1c;color:#eceff0;font:16px/1.5 "Segoe UI",system-ui,sans-serif}
main{max-width:820px;margin:auto;padding:32px 16px 48px}h1{font-size:30px;line-height:1.2;margin:0 0 8px}h2{font-size:22px;margin:36px 0 4px}p{margin:0;color:#b9c1c5}
.row{display:flex;flex-wrap:wrap;gap:8px 16px;align-items:center;padding:8px 0;border-bottom:1px solid #31383c}.row b{flex:1 1 120px;font-weight:600}
.acts{display:flex;gap:8px}button{min-width:52px;min-height:44px;font:inherit;border-radius:6px;border:1px solid #56626a;background:#242a2e;color:inherit;cursor:pointer}
button:hover{background:#303940}button.on{border-color:#ffb454;background:#3a3020}:focus-visible{outline:3px solid #8fd0ff;outline-offset:2px}
</style></head><body><main><h1>Suara monster</h1><p>Tiap tombol satu variasi. Sebut monster, suara, dan nomornya kalau ada yang kurang cocok.</p><p id="msg" role="status"></p><div id="list"></div></main><script>
const DATA=/*DATA*/;let now=null;const list=document.getElementById('list'),msg=document.getElementById('msg');
for(const m of DATA){const h=document.createElement('h2');h.textContent=m.name;list.append(h);
for(const s of m.sounds){const row=document.createElement('div');row.className='row';const b=document.createElement('b');b.textContent=s.label;const acts=document.createElement('div');acts.className='acts';
s.clips.forEach((c,i)=>{const p=document.createElement('button');p.type='button';p.textContent=i+1;p.setAttribute('aria-label','Putar '+m.name+' '+s.label+' '+(i+1));
p.onclick=()=>{if(now){now.a.pause();now.p.classList.remove('on')}const a=new Audio('data:audio/ogg;base64,'+c);now={a,p};p.classList.add('on');a.onended=()=>p.classList.remove('on');a.play().catch(e=>{if(e.name!=='AbortError'){p.classList.remove('on');msg.textContent='Klip gagal diputar.'}})};acts.append(p)});
row.append(b,acts);list.append(row)}}
</script></body></html>"""


def clip(name: str) -> str:
    with open(os.path.join(CLEAN, name), "rb") as fh:
        return base64.b64encode(fh.read()).decode("ascii")


data = [{"name": NAMES[s], "sounds": [{"label": LABELS[e], "clips": [clip(f"{s}{e}_v{v}.ogg") for v in range(1, 5)]} for e in EVENTS]} for s in SPECIES]
with open(os.path.join(HERE, "monsters.html"), "w", encoding="utf-8") as fh:
    fh.write(PAGE.replace("/*DATA*/", json.dumps(data)))
print("ok")
