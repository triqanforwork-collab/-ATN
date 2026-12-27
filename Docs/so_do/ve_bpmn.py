"""Sinh 2 file BPMN 2.0 (kèm toạ độ), kiểm tra cấu trúc. Chạy: python ve_bpmn.py && python xuat_anh.py bpmn"""
import sys, pathlib
from lxml import etree as X
sys.stdout.reconfigure(encoding='utf-8')
OUT=str(pathlib.Path(__file__).parent)+'/'
NS=dict(b='http://www.omg.org/spec/BPMN/20100524/MODEL',di='http://www.omg.org/spec/BPMN/20100524/DI',dc='http://www.omg.org/spec/DD/20100524/DC',d='http://www.omg.org/spec/DD/20100524/DI')
def q(p,t): return '{%s}%s'%(NS[p],t)
SIZE=dict(startEvent=(36,36),endEvent=(36,36),exclusiveGateway=(50,50),parallelGateway=(50,50),task=(112,72),serviceTask=(112,84))
class Diagram:
    def __init__(s,ident,name):
        s.id=ident; s.name=name; s.pools=[]; s.nodes={}; s.flows=[]; s.msgs=[]; s.notes=[]
    def pool(s,i,name,x,y,w,h,black=False): s.pools.append((i,name,x,y,w,h,black))
    def node(s,i,kind,name,cx,cy,parent,label=None,**k):
        w,h=k.pop('size',None) or SIZE[kind]; s.nodes[i]=dict(kind=kind,name=name,x=cx-w/2,y=cy-h/2,w=w,h=h,cx=cx,cy=cy,parent=parent,label=label,**k)
    def flow(s,a,b,pts=None,name=None,label=None): s.flows.append((a,b,pts,name,label))
    def msg(s,a,b,pts,name=None,label=None): s.msgs.append((a,b,pts,name,label))
    def top(s,i,x): return (x,s.nodes[i]['y'])
    def bot(s,i,x): return (x,s.nodes[i]['y']+s.nodes[i]['h'])
    def _auto(s,a,b):
        A,B=s.nodes[a],s.nodes[b]; assert abs(A['cy']-B['cy'])<1,(a,b); return [(A['x']+A['w'],A['cy']),(B['x'],B['cy'])]
    def check(s):
        N=s.nodes; e=[]
        black={p[0] for p in s.pools if p[6]}; pool={p[0] for p in s.pools}
        def top(n):
            while n in N: n=N[n]['parent']
            return n
        for a,b,*_ in s.flows:
            if N[a]['parent']!=N[b]['parent']: e.append(f'luồng tuần tự {a}->{b} vượt biên pool hoặc tiến trình con')
        for a,b,*_ in s.msgs:
            if top(a)==top(b): e.append(f'luồng thông điệp {a}->{b} trong cùng một pool')
            for z in (a,b):
                if z in N and 'Gateway' in N[z]['kind']: e.append(f'luồng thông điệp nối vào cổng {z}')
        for i,n in N.items():
            inn=[f for f in s.flows if f[1]==i]; out=[f for f in s.flows if f[0]==i]; k=n['kind']
            if k=='startEvent' and (inn or len(out)!=1): e.append(f'{i}: sự kiện bắt đầu sai')
            if k=='endEvent' and (out or not inn): e.append(f'{i}: sự kiện kết thúc sai')
            if 'ask' in k or k=='subProcess':
                if not inn or len(out)!=1: e.append(f'{i}: hoạt động có {len(inn)} vào, {len(out)} ra')
            if 'Gateway' in k:
                if len(inn)<2 and len(out)<2: e.append(f'{i}: cổng không rẽ cũng không gộp')
                if k=='exclusiveGateway' and len(out)>1 and any(not f[3] for f in out): e.append(f'{i}: nhánh chưa ghi điều kiện')
        for a,b,pts,*_ in s.flows+s.msgs:
            for (x1,y1),(x2,y2) in zip(pts or [],(pts or [])[1:]):
                if x1!=x2 and y1!=y2: e.append(f'{a}->{b}: đoạn chéo {x1,y1,x2,y2}')
        assert not e,'\n'.join(e)
        print(s.id,'OK:',len(N),'nút,',len(s.flows),'luồng tuần tự,',len(s.msgs),'luồng thông điệp')
    def write(s):
        for i,f in enumerate(s.flows): s.flows[i]=(f[0],f[1],f[2] or s._auto(f[0],f[1]),f[3],f[4])
        s.check()
        R=X.Element(q('b','definitions'),nsmap={None:NS['b'],'bpmndi':NS['di'],'dc':NS['dc'],'di':NS['d']},id='defs_'+s.id,targetNamespace='http://weesay.app/bpmn',name=s.name)
        col=X.SubElement(R,q('b','collaboration'),id='collab_'+s.id)
        for i,n,*_,bl in s.pools: X.SubElement(col,q('b','participant'),id=i,name=n,**({} if bl else dict(processRef='proc_'+i)))
        for k,(a,b,_,n,_2) in enumerate(s.msgs): X.SubElement(col,q('b','messageFlow'),id=f'msg_{k}',sourceRef=a,targetRef=b,**({'name':n.replace(chr(10),' ')} if n else {}))
        fid={(a,b):f'flow_{k}' for k,(a,b,*_) in enumerate(s.flows)}
        def fill(el,par):
            for i,n in s.nodes.items():
                if n['parent']!=par: continue
                e=X.SubElement(el,q('b',n['kind']),id=i,name=n['name'])
                for a,b,*_ in s.flows:
                    if b==i: X.SubElement(e,q('b','incoming')).text=fid[a,b]
                for a,b,*_ in s.flows:
                    if a==i: X.SubElement(e,q('b','outgoing')).text=fid[a,b]
                if n.get('message'): X.SubElement(e,q('b','messageEventDefinition'),id='med_'+i)
                if n['kind']=='subProcess':
                    if n.get('loop'): X.SubElement(e,q('b','standardLoopCharacteristics'))
                    fill(e,i)
            for a,b,_,nm,_2 in s.flows:
                if s.nodes[a]['parent']==par: X.SubElement(el,q('b','sequenceFlow'),id=fid[a,b],sourceRef=a,targetRef=b,**({'name':nm} if nm else {}))
            for i,(text,par2,*_) in enumerate(s.notes):
                if par2==par:
                    t=X.SubElement(el,q('b','textAnnotation'),id=f'note_{i}'); X.SubElement(t,q('b','text')).text=text
        for i,n,*_,bl in s.pools:
            if not bl: fill(X.SubElement(R,q('b','process'),id='proc_'+i,isExecutable='false'),i)
        P=X.SubElement(X.SubElement(R,q('di','BPMNDiagram'),id='dia_'+s.id),q('di','BPMNPlane'),id='plane_'+s.id,bpmnElement='collab_'+s.id)
        def bounds(e,x,y,w,h): X.SubElement(e,q('dc','Bounds'),x=f'{x:g}',y=f'{y:g}',width=f'{w:g}',height=f'{h:g}')
        for i,n,x,y,w,h,bl in s.pools: bounds(X.SubElement(P,q('di','BPMNShape'),id=i+'_di',bpmnElement=i,isHorizontal='true'),x,y,w,h)
        for i,n in s.nodes.items():
            a=dict(id=i+'_di',bpmnElement=i)
            if n['kind']=='subProcess': a['isExpanded']='true'
            if n['kind']=='exclusiveGateway': a['isMarkerVisible']='true'
            e=X.SubElement(P,q('di','BPMNShape'),**a); bounds(e,n['x'],n['y'],n['w'],n['h'])
            if n['label']: bounds(X.SubElement(e,q('di','BPMNLabel')),*n['label'])
        for i,(text,par,x,y,w,h) in enumerate(s.notes): bounds(X.SubElement(P,q('di','BPMNShape'),id=f'note_{i}_di',bpmnElement=f'note_{i}'),x,y,w,h)
        for k,(a,b,pts,nm,lb) in enumerate(s.flows): s._edge(P,fid[a,b],pts,lb)
        for k,(a,b,pts,nm,lb) in enumerate(s.msgs): s._edge(P,f'msg_{k}',pts,lb)
        X.ElementTree(R).write(OUT+s.id+'.bpmn',encoding='UTF-8',xml_declaration=True,pretty_print=True)
    def _edge(s,P,i,pts,lb):
        e=X.SubElement(P,q('di','BPMNEdge'),id=i+'_di',bpmnElement=i)
        for x,y in pts: X.SubElement(e,q('d','waypoint'),x=f'{x:g}',y=f'{y:g}')
        if lb:
            x,y,w,h=lb; X.SubElement(X.SubElement(e,q('di','BPMNLabel')),q('dc','Bounds'),x=f'{x:g}',y=f'{y:g}',width=f'{w:g}',height=f'{h:g}')

# --- 1. Hiện tại: luyện nói khi chưa có WeeSay ---
D=Diagram('bpmn_hien_tai','Quy trình luyện nói tiếng Anh hiện tại, khi chưa có WeeSay')
D.pool('ban','Bạn học hoặc giáo viên (nếu có)',10,10,1260,44,True)
D.pool('nguoi','Người học',10,104,1260,368)
D.pool('ud','Ứng dụng luyện nói (ví dụ ELSA Speak, Duolingo Max)',10,522,1260,44,True)
Y,U,L=288,184,392
D.node('bd','startEvent','Muốn luyện nói',78,Y,'nguoi',(43,309,70,34))
D.node('chon','task','Chọn chủ đề',173,Y,'nguoi')
D.node('co_ud','exclusiveGateway','Dùng ứng dụng luyện nói?',278,Y,'nguoi',(226,216,104,34))
D.node('tim','task','Tìm mẫu câu và từ vựng',411,Y,'nguoi')
D.node('co_ban','exclusiveGateway','Có người luyện cùng?',519,Y,'nguoi',(474,317,90,34))
D.node('noi_ban','task','Nói chuyện với bạn, giáo viên',654,U,'nguoi')
D.node('nghe_nx','task','Nghe nhận xét',796,U,'nguoi')
D.node('noi_mot','task','Tự nói một mình, ghi âm lại',654,Y,'nguoi')
D.node('nghe_lai','task','Nghe lại, tự so với câu mẫu',796,Y,'nguoi')
D.node('noi_ud','task','Hội thoại với AI',654,L,'nguoi')
D.node('xem_ud','task','Xem góp ý của ứng dụng',796,L,'nguoi')
D.node('gop','exclusiveGateway','',907,Y,'nguoi')
D.node('nho','task','Ghi nhớ lỗi cần sửa',1017,Y,'nguoi')
D.node('tiep','exclusiveGateway','Luyện tiếp?',1127,Y,'nguoi',(1082,236,90,17))
D.node('kt','endEvent','Kết thúc buổi luyện',1225,Y,'nguoi',(1190,309,70,34))
for a,b in [('bd','chon'),('chon','co_ud'),('tim','co_ban'),('noi_ban','nghe_nx'),('noi_mot','nghe_lai'),('nghe_lai','gop'),('noi_ud','xem_ud'),('gop','nho'),('nho','tiep')]: D.flow(a,b)
D.flow('co_ud','tim',None,'Không',(307,267,44,17)); D.flow('co_ud','noi_ud',[(278,313),(278,L),(598,L)],'Có',(284,323,20,17))
D.flow('co_ban','noi_mot',None,'Không',(549,267,44,17)); D.flow('co_ban','noi_ban',[(519,263),(519,U),(598,U)],'Có',(525,196,20,17))
D.flow('nghe_nx','gop',[(852,U),(907,U),(907,263)]); D.flow('xem_ud','gop',[(852,L),(907,L),(907,313)])
D.flow('tiep','kt',None,'Không',(1157,264,44,17))
D.flow('tiep','chon',[(1127,313),(1127,452),(173,452),(173,324)],'Có',(1133,324,20,17))
D.msg('noi_ban','ban',[D.top('noi_ban',632),(632,54)],'Câu nói',(575,72,52,17)); D.msg('ban','noi_ban',[(676,54),D.top('noi_ban',676)],'Lời đáp',(682,72,52,17))
D.msg('ban','nghe_nx',[(796,54),D.top('nghe_nx',796)],'Nhận xét',(802,72,60,17))
D.msg('noi_ud','ud',[D.bot('noi_ud',632),(632,522)],'Câu nói',(575,489,52,17)); D.msg('ud','noi_ud',[(676,522),D.bot('noi_ud',676)],'Lời đáp',(682,489,52,17))
D.msg('ud','xem_ud',[(796,522),D.bot('xem_ud',796)],'Góp ý',(802,489,42,17))
D.write()

# --- 2. Khi dùng WeeSay ---
D=Diagram('bpmn_weesay','Quy trình luyện hội thoại với WeeSay')
D.pool('hoc','Người học',10,10,1260,144); D.pool('app','Hệ thống WeeSay',10,202,1260,290); D.pool('ai','Dịch vụ AI (nhận dạng giọng nói, mô hình ngôn ngữ lớn)',10,540,1260,44,True)
a,c,u,l,g=88,346,284,412,188
D.node('h_bd','startEvent','Muốn luyện nói',78,a,'hoc',(43,109,70,34))
D.node('h_chon','task','Chọn tình huống, chế độ phản hồi',172,a,'hoc')
D.node('h_noi','task','Giữ nút micro, nói một câu',506,a,'hoc')
D.node('h_nghe','task','Nghe lời đáp, xem góp ý nếu muốn',868,a,'hoc')
D.node('h_tiep','exclusiveGateway','Nói tiếp?',1002,a,'hoc',(957,118,90,17))
D.node('h_tk','task','Bấm Kết thúc, xem tổng kết',1140,a,'hoc')
D.node('h_kt','endEvent','Xong buổi luyện',1232,a,'hoc',(1199,109,66,34))
for x,y in [('h_bd','h_chon'),('h_chon','h_noi'),('h_noi','h_nghe'),('h_nghe','h_tiep'),('h_tk','h_kt')]: D.flow(x,y)
D.flow('h_tiep','h_tk',None,'Không',(1030,64,44,17)); D.flow('h_tiep','h_noi',[(1002,63),(1002,28),(506,28),(506,52)],'Có',(976,38,20,17))
D.node('a_bd','startEvent','Mở tab Luyện nói',78,c,'app',(43,367,70,34),message=True)
D.node('a_goi','task','Hiển thị tình huống gợi ý kèm lý do',172,c,'app')
D.node('a_mo','task','Mở phiên, đọc câu mở đầu',306,c,'app')
D.node('luot','subProcess','Một lượt nói',723,346,'app',size=(680,268),loop=True)
D.node('a_kt','task','Tổng kết phiên, cập nhật hồ sơ lỗi và gợi ý',1140,c,'app',size=(112,84))
D.node('a_end','endEvent','Đã lưu phiên',1232,c,'app',(1206,367,52,34))
for x,y in [('a_bd','a_goi'),('a_goi','a_mo'),('a_mo','luot'),('luot','a_kt'),('a_kt','a_end')]: D.flow(x,y)
D.node('l_bd','startEvent','',415,c,'luot')
D.node('l_stt','serviceTask','Nhận dạng giọng nói',508,c,'luot')
D.node('l_tach','parallelGateway','',606,c,'luot')
D.node('l_dap','serviceTask','Tạo lời đáp nhập vai',736,u,'luot',size=(120,84))
D.node('l_cham','serviceTask','Chấm ngầm 4 tiêu chí',694,l,'luot')
D.node('l_doc','task','Hiển thị và đọc lời đáp',874,u,'luot')
D.node('l_mode','exclusiveGateway','Chế độ luyện tập?',829,l,'luot',(793,350,72,34))
D.node('l_mau','task','Hiện chấm xanh hoặc vàng',940,l,'luot')
D.node('l_k1','endEvent','',1034,u,'luot'); D.node('l_k2','endEvent','',1034,l,'luot')
for x,y in [('l_bd','l_stt'),('l_stt','l_tach'),('l_dap','l_doc'),('l_doc','l_k1'),('l_cham','l_mode'),('l_mau','l_k2')]: D.flow(x,y)
D.flow('l_tach','l_dap',[(606,321),(606,u),(676,u)]); D.flow('l_tach','l_cham',[(606,371),(606,l),(638,l)])
D.flow('l_mode','l_mau',None,'Có',(858,392,20,17)); D.flow('l_mode','l_k2',[(829,437),(829,464),(1034,464),(1034,430)],'Không',(835,444,44,17))
D.msg('hoc','a_bd',[(78,154),(78,328)])
D.msg('a_goi','h_chon',[D.top('a_goi',152),D.bot('h_chon',152)],'Gợi ý',(108,170,38,17))
D.msg('h_chon','a_mo',[D.bot('h_chon',192),(192,g),(288,g),D.top('a_mo',288)],'Lựa chọn',(202,168,64,17))
D.msg('a_mo','h_noi',[D.top('a_mo',324),(324,g),(488,g),D.bot('h_noi',488)],'Câu mở đầu',(366,168,84,17))
D.msg('h_noi','l_stt',[D.bot('h_noi',524),D.top('l_stt',524)],'Câu nói',(530,170,52,17))
D.msg('l_doc','h_nghe',[D.top('l_doc',850),D.bot('h_nghe',850)],'Lời đáp',(793,170,52,17))
D.msg('l_mau','h_nghe',[D.top('l_mau',962),(962,g),(886,g),D.bot('h_nghe',886)],'Góp ý',(892,168,42,17))
D.msg('h_tk','a_kt',[D.bot('h_tk',1122),D.top('a_kt',1122)],'Kết thúc',(1060,170,57,17)); D.msg('a_kt','h_tk',[D.top('a_kt',1158),D.bot('h_tk',1158)],'Tổng kết',(1164,170,60,17))
D.msg('l_stt','ai',[D.bot('l_stt',492),(492,540)],'Âm thanh',(424,508,62,17)); D.msg('ai','l_stt',[(524,540),D.bot('l_stt',524)],'Văn bản',(530,508,56,17))
D.msg('l_cham','ai',[D.bot('l_cham',664),(664,540)],'Câu nói',(607,508,52,17)); D.msg('ai','l_cham',[(686,540),D.bot('l_cham',686)],'Điểm, lỗi',(692,508,62,17))
D.msg('l_dap','ai',[D.bot('l_dap',766),(766,540)],'Câu nói',(709,334,52,17)); D.msg('ai','l_dap',[(784,540),D.bot('l_dap',784)],'Lời đáp',(790,508,52,17))
D.write()
