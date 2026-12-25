"""Xuất ảnh sơ đồ bằng Edge chạy ngầm.
python xuat_anh.py bpmn       dựng mọi file .bpmn bằng bpmn-js (thư viện chuẩn của bpmn.io) → SVG, PNG, in cảnh báo khi nhập file
python xuat_anh.py ten1 ten2  chụp ten1.svg, ten2.svg → PNG"""
import subprocess, sys, os, html, re, pathlib, tempfile, json
sys.stdout.reconfigure(encoding='utf-8')
EDGE=r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'; OUT=pathlib.Path(__file__).parent; HERE=pathlib.Path(tempfile.gettempdir())/'weesay_so_do'; HERE.mkdir(exist_ok=True)
def edge(*a): return subprocess.run([EDGE,'--headless=new','--disable-gpu','--no-first-run','--user-data-dir='+str(HERE/'edge_prof'),*a],capture_output=True,timeout=60)
def shot(svg,png,scale=3):
    s=pathlib.Path(svg).read_text(encoding='utf-8'); w,h=[round(float(x)) for x in re.search(r'viewBox="[-\d.]+ [-\d.]+ ([\d.]+) ([\d.]+)"',s).groups()]
    t=HERE/'shot.html'; t.write_text('<!doctype html><meta charset=utf-8><style>*{margin:0;padding:0}svg{display:block}</style>'+s[s.index('<svg'):],encoding='utf-8')
    if os.path.exists(png): os.remove(png)
    edge(f'--window-size={w},{h}',f'--force-device-scale-factor={scale}','--hide-scrollbars',f'--screenshot={png}',t.as_uri()); assert os.path.exists(png),png
    from PIL import Image
    Image.open(png).convert('RGB').quantize(64).save(png,optimize=True)  # hình nét, 64 màu là đủ, file nhẹ
    return w,h
def bpmn(name):
    xml=(OUT/f'{name}.bpmn').read_text(encoding='utf-8')
    page='''<!doctype html><meta charset=utf-8><div id=c style="width:1500px;height:900px"></div><pre id=o></pre>
<script src="https://unpkg.com/bpmn-js@18.33.1/dist/bpmn-viewer.production.min.js"></script><script>
(async()=>{const v=new BpmnJS({container:'#c',textRenderer:{defaultStyle:{fontFamily:'Arial',fontSize:15,lineHeight:1.2},externalStyle:{fontSize:14,lineHeight:1.2}},bpmnRenderer:{defaultLabelColor:'#111',defaultStrokeColor:'#193B2B',defaultFillColor:'#fff'}});
let r;try{r=await v.importXML(%s)}catch(e){document.getElementById('o').textContent='LOI '+e;return}
const {svg}=await v.saveSVG();document.getElementById('o').textContent=JSON.stringify({w:r.warnings.map(x=>x.message),svg})})()</script>'''%json.dumps(xml)
    f=HERE/'bpmn.html'; f.write_text(page,encoding='utf-8')
    dom=edge('--virtual-time-budget=15000','--dump-dom',f.as_uri()).stdout.decode('utf-8')
    txt=html.unescape(re.search(r'<pre id="o">(.*?)</pre>',dom,re.S)[1]); assert txt.startswith('{'),txt[:300]
    j=json.loads(txt); print(name,'cảnh báo khi nhập:',j['w'])
    svg=j['svg'][j['svg'].index('<svg'):]; (OUT/f'{name}.svg').write_text(svg,encoding='utf-8')
    print(name,shot(OUT/f'{name}.svg',str(OUT/f'{name}.png')))
if __name__=='__main__':
    for n in sys.argv[1:]:
        if n=='bpmn':
            for f in sorted(OUT.glob('*.bpmn')): bpmn(f.stem)
        else: print(n,shot(OUT/f'{n}.svg',str(OUT/f'{n}.png')))
