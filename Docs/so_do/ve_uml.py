"""Vẽ 4 biểu đồ use case và 6 biểu đồ tuần tự (ký hiệu UML 2.5) ra SVG.
Chạy: python ve_uml.py, rồi python xuat_anh.py <tên file in ra màn hình>
Script dừng nếu đường nối cắt qua một use case khác hoặc nhãn đè lên hình.
"""
import math, pathlib, sys
from html import escape
from PIL import ImageFont
sys.stdout.reconfigure(encoding='utf-8')
OUT = pathlib.Path(__file__).parent
INK, TXT, FILL = '#193B2B', '#111', '#EEF5F0'
_font = {}

def tw(s, size, bold=False):
    k = 'arialbd.ttf' if bold else 'arial.ttf'
    if k not in _font: _font[k] = ImageFont.truetype(k, 100)
    return _font[k].getlength(s) * size / 100

def wrap(s, size, maxw, bold=False):
    out = []
    for part in s.split('\n'):
        cur = ''
        for w in part.split(' '):
            t = (cur + ' ' + w).strip()
            if cur and tw(t, size, bold) > maxw: out.append(cur); cur = w
            else: cur = t
        out.append(cur)
    return out

def balance(s, size, maxw):
    """Ngắt dòng như wrap nhưng chia đều, tránh rớt một chữ xuống dòng cuối"""
    n = len(wrap(s, size, maxw)); w = maxw
    while w > 30 and len(wrap(s, size, w - 4)) == n and max(tw(t, size) for t in wrap(s, size, w - 4)) <= w - 4: w -= 4
    return wrap(s, size, w)

class Svg:
    def __init__(s, name, title, desc): s.name, s.title, s.desc, s.el = name, title, desc, ([], [], [], [])
    def add(s, layer, x): s.el[layer].append(x)
    def line(s, layer, pts, dash=False, end=None, w=1.4):
        p = ' '.join(f'{x:.1f},{y:.1f}' for x, y in pts)
        s.add(layer, f'<polyline points="{p}" fill="none" stroke="{INK}" stroke-width="{w}"' + (' stroke-dasharray="6 4"' if dash else '') + (f' marker-end="url(#{end})"' if end else '') + '/>')
    def rect(s, layer, x, y, w, h, fill='#fff', rx=0, sw=1.4): s.add(layer, f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx}" fill="{fill}" stroke="{INK}" stroke-width="{sw}"/>')
    def text(s, layer, x, y, lines, size=13, anchor='middle', bold=False, bg=False):
        """y là tâm của khối chữ"""
        lh = size * 1.2; y0 = y - lh * (len(lines) - 1) / 2
        if bg:
            w = max(tw(t, size, bold) for t in lines) + 6; x0 = x - w / 2 if anchor == 'middle' else x - 3
            s.add(layer, f'<rect x="{x0:.1f}" y="{y - lh * len(lines) / 2:.1f}" width="{w:.1f}" height="{lh * len(lines):.1f}" fill="#fff"/>')
        for i, t in enumerate(lines):
            s.add(layer, f'<text x="{x:.1f}" y="{y0 + i * lh + size * .35:.1f}" font-size="{size}" text-anchor="{anchor}"' + (' font-weight="700"' if bold else '') + f'>{escape(t)}</text>')
    def man(s, layer, x, y):
        """Hình người, y là đỉnh đầu, cao 44"""
        s.add(layer, f'<g fill="#fff" stroke="{INK}" stroke-width="1.6"><circle cx="{x}" cy="{y + 7}" r="7"/><path d="M{x} {y + 14}V{y + 29}M{x - 12} {y + 20}H{x + 12}M{x - 10} {y + 44}L{x} {y + 29}L{x + 10} {y + 44}" fill="none"/></g>')
    def save(s, w, h):
        body = '\n'.join(x for l in s.el for x in l)
        (OUT / f'{s.name}.svg').write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:.0f} {h:.0f}" width="{w:.0f}" height="{h:.0f}" role="img" aria-labelledby="{s.name}-title {s.name}-desc" font-family="Arial, sans-serif" fill="{TXT}">
<title id="{s.name}-title">{escape(s.title)}</title><desc id="{s.name}-desc">{escape(s.desc)}</desc>
<defs><marker id="day" viewBox="0 0 10 10" refX="9.5" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse"><path d="M0 0L10 5L0 10z" fill="{INK}"/></marker>
<marker id="ho" viewBox="0 0 10 10" refX="9.5" refY="5" markerWidth="9" markerHeight="9" orient="auto-start-reverse"><path d="M0 .5L9.5 5L0 9.5" fill="none" stroke="{INK}" stroke-width="1.4"/></marker></defs>
<rect width="100%" height="100%" fill="#fff"/>
{body}
</svg>''', encoding='utf-8', newline='\n')
        print(s.name, end=' ')

# ---------- use case ----------
RX, RY = 86, 28
def usecase(name, title, desc, W, H, box, actors, cases, links, rels=()):
    """actors: id -> (x, y đỉnh đầu, tên); cases: id -> (x, y, mã, tên); links: (actor, case); rels: (từ, tới, loại, điều kiện, góc đầu, góc cuối)"""
    g = Svg(name, title, desc); x, y, w, h = box
    g.rect(0, x, y, w, h, '#fff'); g.text(0, x + w / 2, y + 15, ['WeeSay'], 13.5, bold=True)
    seg, lab = [], []
    for a, c in links:
        ax, ay, _ = actors[a]; cx, cy = cases[c][:2]; d = 1 if cx > ax else -1
        p, q = (ax + d * 18, ay + 22), (cx - d * RX, cy); g.line(1, [p, q]); seg.append((p, q, {c}))
    def edge(c, tx, ty, ang):
        cx, cy = cases[c][:2]
        if ang is not None: r = math.radians(ang); return cx + RX * math.cos(r), cy + RY * math.sin(r)
        dx, dy = tx - cx, ty - cy; t = 1 / math.hypot(dx / RX, dy / RY); return cx + t * dx, cy + t * dy
    for a, b, kind, cond, a1, a2 in rels:
        q = edge(b, *cases[a][:2], a2); p = edge(a, *(q if a2 is not None else cases[b][:2]), a1); g.line(1, [p, q], True, 'ho'); seg.append((p, q, {a, b}))
        ls = [f'«{kind}»'] + ([f'[{cond}]'] if cond else []); mx, my = (p[0] + q[0]) / 2, (p[1] + q[1]) / 2
        g.text(2, mx, my, ls, 12, bg=True); lw = max(tw(t, 12) for t in ls) / 2 + 3; lab.append((mx - lw, my - 7.2 * len(ls), mx + lw, my + 7.2 * len(ls), a, b))
    for i, (cx, cy, code, text) in cases.items():
        g.add(1, f'<ellipse cx="{cx}" cy="{cy}" rx="{RX}" ry="{RY}" fill="{FILL}" stroke="{INK}" stroke-width="1.4"/>')
        ls = wrap(text, 13, 140); assert len(ls) <= 2, text; n = len(ls) + bool(code); top = cy - 15.6 * n / 2 + 7.8
        if code: g.text(1, cx, top, [code], 12, bold=True)
        g.text(1, cx, top + 15.6 * bool(code) + 7.8 * (len(ls) - 1), ls, 13)
    for ax, ay, text in actors.values():
        g.man(1, ax, ay); ls = wrap(text, 13, 104); g.text(1, ax, ay + 50 + 7.8 * len(ls), ls, 13)
    err = []
    for p, q, own in seg:
        for i, c in cases.items():
            if i not in own and any(math.hypot((p[0] + (q[0] - p[0]) * k / 80 - c[0]) / RX, (p[1] + (q[1] - p[1]) * k / 80 - c[1]) / RY) < 1.03 for k in range(81)): err.append(f'đường {own} cắt qua {i}')
        for x0, y0, x1, y1, a, b in lab:
            if own != {a, b} and any(x0 < p[0] + (q[0] - p[0]) * k / 80 < x1 and y0 < p[1] + (q[1] - p[1]) * k / 80 < y1 for k in range(81)): err.append(f'đường {own} cắt nhãn {a}-{b}')
    for x0, y0, x1, y1, a, b in lab:
        for i, c in cases.items():
            if math.hypot((max(x0, min(c[0], x1)) - c[0]) / RX, (max(y0, min(c[1], y1)) - c[1]) / RY) < 1: err.append(f'nhãn {a}-{b} đè {i}')
    assert not err, (name, err)
    g.save(W, H)

# ---------- tuần tự ----------
FS = 12.5
class Seq:
    """on/off: thanh kích hoạt; msg: lời gọi đồng bộ; ret: trả về; self_: tự gọi; frag/els/end: khung alt, opt, loop, par, break"""
    def __init__(s, name, title, desc, parts, W=660, xs=None):
        s.g = Svg(name, title, desc); s.W = W; s.top = 78; s.y = s.top + 6; s.k = 0; s.act = {}; s.stack = []; s.right = 0
        n = len(parts); s.x = {p[0]: (xs[i] if xs else 52 + i * (W - 52 - 60) / (n - 1)) for i, p in enumerate(parts)}
        for i, label, *a in parts:
            x = s.x[i]
            if a: s.g.man(3, x, 6); s.g.text(3, x, 62, [label], 13, bold=True)
            else:
                ls = wrap(label, 13, 92, True); s.g.rect(3, x - 50, 34, 100, 38, FILL, 3); s.g.text(3, x, 53, ls, 13, bold=True); assert len(ls) < 3, label
    def _span(s, a, b):
        s.right = max(s.right, b)
        for f in s.stack: f['a'] = min(f['a'], a); f['b'] = max(f['b'], b)
    def on(s, *ids):
        for i in ids: s.act[i] = s.y
    def off(s, *ids):
        for i in ids: y = s.act.pop(i); s.g.rect(1, s.x[i] - 4, y, 8, s.y + 5 - y, FILL, 0, 1.1)
    def msg(s, a, b, text, ret=False, end=None, act=False):
        if act: s.act[b] = 0
        s.k += 1; d = 1 if s.x[b] > s.x[a] else -1
        xa, xb = s.x[a] + (4 * d if a in s.act else 0), s.x[b] - (4 * d if b in s.act else 0)
        ls = balance(f'{s.k}. {text}', FS, abs(xb - xa) - 12); assert max(tw(t, FS) for t in ls) <= abs(xb - xa) - 4, (s.g.name, text)
        s.y += 13 + 15 * len(ls); s.act.update({b: s.y} if act else {}); s.g.line(2, [(xa, s.y), (xb, s.y)], ret, end or ('ho' if ret else 'day'), 1.3)
        s.g.text(2, (xa + xb) / 2, s.y - 6.5 - 7.5 * len(ls), ls, FS, bg=True); s._span(min(xa, xb), max(xa, xb))
    def ret(s, a, b, text): s.msg(a, b, text, True)
    def self_(s, a, text, maxw=120):
        s.k += 1; x = s.x[a] + (4 if a in s.act else 0); ls = balance(f'{s.k}. {text}', FS, maxw); s.y += 12; h = max(16, 15 * len(ls) - 6)
        s.g.line(2, [(x, s.y), (x + 24, s.y), (x + 24, s.y + h), (x, s.y + h)], False, 'day', 1.3)
        s.g.text(2, x + 30, s.y + h / 2, ls, FS, 'start', bg=True); s.y += h; s._span(x, x + 32 + max(tw(t, FS) for t in ls))
    def frag(s, op, guard): s.y += 12; s.stack.append(dict(op=op, g=guard, y=s.y, a=1e9, b=0, sep=[])); s.y += 20
    def els(s, guard): s.y += 14; s.stack[-1]['sep'].append((s.y, guard)); s.y += 16
    def end(s):
        f = s.stack.pop(); s.y += 12; a, b = f['a'] - 14, f['b'] + 14; t = tw(f['op'], 12, True) + 14
        b = max([b, a + t + 16 + tw(f"[{f['g']}]", 12)] + [a + 16 + tw(f'[{z}]', 12) for _, z in f['sep']])
        s.g.add(1, f'<rect x="{a:.1f}" y="{f["y"]:.1f}" width="{b - a:.1f}" height="{s.y - f["y"]:.1f}" fill="none" stroke="{INK}" stroke-width="1.1"/>')
        s.g.add(3, f'<path d="M{a:.1f} {f["y"]:.1f}h{t:.1f}v11l-6 6H{a:.1f}z" fill="{FILL}" stroke="{INK}" stroke-width="1.1"/>'); s.g.text(3, a + 6, f['y'] + 8.5, [f['op']], 12, 'start', True)
        s.g.text(3, a + t + 8, f['y'] + 10, [f"[{f['g']}]"], 12, 'start', bg=True)
        for y, z in f['sep']: s.g.line(1, [(a, y), (b, y)], True, None, 1.1); s.g.text(3, a + 8, y + 10, [f'[{z}]'], 12, 'start', bg=True)
        s._span(a, b); s.y += 2
    def save(s):
        assert not s.act and not s.stack; s.y += 16; a = [e for e in s.x.values()]
        for x in a: s.g.line(0, [(x, s.top - 5), (x, s.y)], True, None, 1)
        W = max(s.W, s.right + 6); assert W <= 700, (s.g.name, W); s.g.save(W, s.y + 6)

def use_cases():
    L = lambda n, x, y, t: (f'L{n}', (x, y, f'UC-L{n}', t)); A = lambda n, y, t: (f'A{n}', (254, y, f'UC-A{n}', t))
    usecase('uc_tong_quat', 'Biểu đồ use case tổng quát', 'Bảy nhóm chức năng của WeeSay và các tác nhân: người học, quản trị viên, năm dịch vụ ngoài.', 660, 600, (124, 8, 410, 584),
        dict(nh=(56, 150, 'Người\nhọc'), qt=(56, 442, 'Quản trị\nviên'), gg=(600, 14, 'Dịch vụ đăng nhập Google'), sm=(600, 122, 'Dịch vụ gửi email/SMS'), st=(600, 230, 'Dịch vụ nhận dạng giọng nói'), lm=(600, 352, 'Dịch vụ LLM'), tb=(600, 456, 'Dịch vụ nhận giọng nói của thiết bị')),
        {k: (329, y, '', t) for k, y, t in [('g1', 72, 'Quản lý tài khoản'), ('g2', 152, 'Luyện nói\ntheo tình huống'), ('g3', 232, 'Củng cố kiến thức'), ('g4', 312, 'Theo dõi tiến bộ'), ('g5', 392, 'Đăng nhập web quản trị'), ('g6', 472, 'Quản lý nội dung và người dùng'), ('g7', 552, 'Giám sát và cấu hình hệ thống')]},
        [('nh', 'g1'), ('nh', 'g2'), ('nh', 'g3'), ('nh', 'g4'), ('qt', 'g5'), ('qt', 'g6'), ('qt', 'g7'), ('gg', 'g1'), ('sm', 'g1'), ('st', 'g2'), ('lm', 'g2'), ('tb', 'g3')])
    usecase('uc_nguoi_hoc_luyen_noi', 'Biểu đồ use case của người học: luyện nói, củng cố, theo dõi tiến bộ', 'Các use case UC-L05 đến UC-L14 và quan hệ include, extend giữa chúng.', 680, 802, (112, 8, 452, 786),
        dict(nh=(48, 356, 'Người\nhọc'), st=(622, 84, 'Dịch vụ nhận dạng giọng nói'), lm=(622, 196, 'Dịch vụ LLM'), tb=(622, 598, 'Dịch vụ nhận giọng nói của thiết bị')),
        dict([L('06', 214, 66, 'Chọn tình huống luyện'), L('07', 214, 164, 'Luyện hội thoại với AI'), L('05', 462, 80, 'Đồng ý xử lý dữ liệu'), L('08', 462, 268, 'Xem góp ý\ncủa một lượt nói'), L('09', 462, 400, 'Xem tổng kết phiên'),
              L('10', 214, 480, 'Xem lịch sử\nvà xu hướng lỗi'), L('14', 214, 550, 'Xem chuỗi ngày học'), L('11', 214, 620, 'Ôn từ vựng theo lộ trình'), L('12', 214, 690, 'Ôn ngữ pháp'), L('13', 214, 760, 'Tra bảng phiên âm IPA')]),
        [('nh', c) for c in ('L06', 'L07', 'L10', 'L14', 'L11', 'L12', 'L13')] + [('st', 'L07'), ('lm', 'L07'), ('tb', 'L11')],
        [('L05', 'L07', 'extend', 'chưa đồng ý', None, None), ('L08', 'L07', 'extend', 'chế độ luyện tập', None, None), ('L07', 'L09', 'include', '', 88, 180), ('L08', 'L09', 'extend', 'xem lại từng lượt', None, None), ('L09', 'L10', 'extend', 'chọn phiên cũ', None, None)])
    usecase('uc_nguoi_hoc_tai_khoan', 'Biểu đồ use case của người học: tài khoản và cài đặt', 'Các use case UC-L01 đến UC-L05 và UC-L15 đến UC-L17.', 680, 570, (112, 8, 452, 554),
        dict(nh=(48, 256, 'Người\nhọc'), gg=(622, 74, 'Dịch vụ đăng nhập Google'), sm=(622, 224, 'Dịch vụ gửi email/SMS')),
        dict([L('01', 214, 66, 'Đăng ký tài khoản'), L('02', 214, 152, 'Đăng nhập'), L('03', 462, 246, 'Khôi phục mật khẩu'), L('04', 214, 282, 'Làm khảo sát đầu vào'), L('05', 462, 376, 'Đồng ý xử lý dữ liệu'),
              L('15', 214, 378, 'Xem hồ sơ\nvà chỉnh cài đặt'), L('16', 214, 452, 'Xóa tài khoản'), L('17', 214, 526, 'Đăng xuất')]),
        [('nh', c) for c in ('L01', 'L02', 'L04', 'L15', 'L16', 'L17')] + [('gg', 'L01'), ('gg', 'L02'), ('sm', 'L03')],
        [('L03', 'L02', 'extend', 'quên mật khẩu', None, None), ('L05', 'L04', 'extend', 'lần đầu', None, None)])
    usecase('uc_quan_tri', 'Biểu đồ use case của quản trị viên', 'Tám use case UC-A01 đến UC-A08 trên web quản trị.', 372, 600, (142, 8, 222, 584), dict(qt=(56, 270, 'Quản trị\nviên')),
        dict([A('01', 66, 'Đăng nhập web quản trị'), A('02', 136, 'Quản lý tình huống'), A('03', 206, 'Quản lý người dùng'), A('04', 276, 'Xem thống kê\ntổng quan'), A('05', 346, 'Xem lại phiên luyện, đánh dấu góp ý sai'), A('06', 416, 'Theo dõi lời gọi AI và xuất CSV'), A('07', 486, 'Cấu hình mô hình'), A('08', 556, 'Quản lý prompt')]),
        [('qt', f'A0{i}') for i in range(1, 9)])

def tuan_tu():
    NH, UD, BE, DB = ('nh', 'Người học', 1), ('ud', 'Ứng dụng'), ('be', 'Backend'), ('db', 'Cơ sở dữ liệu')
    # SD-01
    s = Seq('sd_01_dang_nhap', 'Biểu đồ tuần tự: đăng nhập', 'Mở ứng dụng, kiểm tra phiên đã lưu, đăng nhập bằng mật khẩu và xử lý khi sai mật khẩu.', [NH, UD, BE, DB])
    s.msg('nh', 'ud', 'Mở ứng dụng', act=True); s.self_('ud', 'Đọc phiên đã lưu trên máy')
    s.frag('opt', 'có phiên đã lưu'); s.msg('ud', 'be', 'Kiểm tra phiên', act=True); s.ret('be', 'ud', 'Còn hạn hay hết hạn, tên người học'); s.off('be'); s.end()
    s.frag('alt', 'phiên còn hạn'); s.ret('ud', 'nh', 'Màn chào mừng có tên người học')
    s.els('không có phiên hoặc phiên hết hạn'); s.ret('ud', 'nh', 'Màn đăng nhập'); s.msg('nh', 'ud', 'Nhập email hoặc số điện thoại, mật khẩu'); s.self_('ud', 'Kiểm tra dữ liệu nhập')
    s.msg('ud', 'be', 'Yêu cầu đăng nhập', act=True); s.msg('be', 'db', 'Tìm tài khoản', act=True); s.ret('db', 'be', 'Mật khẩu đã băm, trạng thái'); s.off('db'); s.self_('be', 'So mật khẩu với bản đã băm')
    s.frag('alt', 'đúng mật khẩu, tài khoản không bị khóa'); s.ret('be', 'ud', 'Phiên đăng nhập (JWT)'); s.self_('ud', 'Lưu phiên trên máy'); s.ret('ud', 'nh', 'Trang chủ, hoặc khảo sát nếu chưa làm')
    s.els('sai mật khẩu hoặc tài khoản bị khóa'); s.msg('be', 'db', 'Ghi số lần sai liên tiếp'); s.ret('be', 'ud', 'Từ chối đăng nhập'); s.off('be'); s.ret('ud', 'nh', 'Thông báo lỗi chung'); s.end(); s.end(); s.off('ud'); s.save()
    # SD-02
    s = Seq('sd_02_quen_mat_khau', 'Biểu đồ tuần tự: khôi phục mật khẩu', 'Gửi mã OTP qua email hoặc SMS, xác minh mã, đặt mật khẩu mới.', [NH, UD, BE, DB, ('sv', 'Dịch vụ email/SMS')])
    s.msg('nh', 'ud', 'Quên mật khẩu, nhập email hoặc số điện thoại', act=True); s.msg('ud', 'be', 'Yêu cầu gửi mã', act=True); s.msg('be', 'db', 'Tìm tài khoản', act=True); s.ret('db', 'be', 'Có hoặc không có'); s.off('db')
    s.frag('opt', 'có tài khoản'); s.self_('be', 'Tạo mã OTP 6 chữ số', 100); s.msg('be', 'db', 'Lưu mã, hạn 180 giây'); s.msg('be', 'sv', 'Gửi mã OTP'); s.msg('sv', 'nh', 'Email hoặc tin nhắn chứa mã', end='ho'); s.end()
    s.ret('be', 'ud', 'Cùng một thông báo cho mọi trường hợp'); s.off('be'); s.ret('ud', 'nh', 'Màn nhập mã, đếm ngược')
    s.frag('loop', 'tới khi đúng mã; hết hạn thì gửi lại mã'); s.msg('nh', 'ud', 'Nhập mã'); s.msg('ud', 'be', 'Xác minh mã', act=True); s.msg('be', 'db', 'Đọc mã, thời hạn'); s.self_('be', 'Đối chiếu mã, thời hạn', 100); s.ret('be', 'ud', 'Đúng, sai hoặc hết hạn'); s.off('be'); s.end()
    s.msg('nh', 'ud', 'Nhập mật khẩu mới hai lần'); s.msg('ud', 'be', 'Đặt mật khẩu mới', act=True); s.msg('be', 'db', 'Lưu mật khẩu đã băm, hủy mã'); s.ret('be', 'ud', 'Đã đổi mật khẩu'); s.off('be'); s.ret('ud', 'nh', 'Màn đăng nhập'); s.off('ud'); s.save()
    # SD-03
    s = Seq('sd_03_mot_luot_noi', 'Biểu đồ tuần tự: một lượt nói', 'Ghi âm, nhận dạng giọng nói, gọi LLM song song để nhập vai và phân tích; ứng dụng nhận lời đáp ngay rồi hỏi lại góp ý.', [NH, UD, BE, ('wh', 'Whisper (Groq)'), ('lm', 'Lớp trung gian LLM'), DB])
    s.msg('nh', 'ud', 'Giữ nút micro, nói, nhả nút', act=True); s.msg('ud', 'be', 'Gửi tệp ghi âm', act=True); s.self_('be', 'Lưu tệp ghi âm', 100); s.msg('be', 'wh', 'Nhận dạng giọng nói', act=True); s.ret('wh', 'be', 'Văn bản, mốc thời gian'); s.off('wh')
    s.frag('break', 'bản ghi không có lời nói'); s.ret('be', 'ud', 'Chưa nghe rõ'); s.ret('ud', 'nh', 'Mời nói lại'); s.end()
    s.msg('be', 'db', 'Lưu lượt nói, độ trôi chảy tính từ mốc thời gian')
    s.frag('par', 'nhập vai'); s.msg('be', 'lm', 'Tạo lời đáp theo vai, mốc và lịch sử hội thoại', act=True); s.ret('lm', 'be', 'Lời đáp'); s.off('lm'); s.msg('be', 'db', 'Lưu lời đáp'); s.ret('be', 'ud', 'Câu nghe được, lời đáp'); s.ret('ud', 'nh', 'Hiển thị, đọc lời đáp')
    s.els('phân tích'); s.msg('be', 'lm', 'Phân tích câu nói theo ngữ cảnh, từ vựng mục tiêu', act=True); s.ret('lm', 'be', 'Kết quả phân tích đúng schema'); s.off('lm'); s.msg('be', 'db', 'Lưu góp ý, lỗi, từ mục tiêu đã dùng'); s.end()
    s.frag('loop', 'mỗi giây, tới khi chấm xong hoặc quá 30 giây'); s.msg('ud', 'be', 'Hỏi góp ý của lượt'); s.ret('be', 'ud', 'Đang chấm, hoặc góp ý'); s.end(); s.off('be')
    s.ret('ud', 'nh', 'Cập nhật mốc, góp ý'); s.off('ud'); s.save()
    # SD-04
    s = Seq('sd_04_goi_llm', 'Biểu đồ tuần tự: gọi LLM có thử lại và dự phòng', 'Lớp trung gian gọi mô hình chính, thử lại, chuyển mô hình dự phòng và báo lỗi trung thực khi mọi mô hình lỗi.', [('be', 'Backend'), ('lt', 'Lớp trung gian LLM'), ('m1', 'Mô hình chính'), ('m2', 'Mô hình dự phòng'), DB])
    s.msg('be', 'lt', 'Prompt, schema', act=True); s.msg('lt', 'db', 'Đọc cấu hình: thứ tự mô hình, thời gian chờ', act=True); s.ret('db', 'lt', 'Cấu hình đang áp dụng'); s.off('db')
    s.frag('loop', 'tối đa 3 lần, dừng khi có kết quả đúng schema hoặc hết giờ chờ'); s.msg('lt', 'm1', 'Gọi mô hình', act=True); s.ret('m1', 'lt', 'Kết quả, lỗi hoặc hết giờ chờ'); s.off('m1'); s.self_('lt', 'Kiểm tra JSON theo schema', 200); s.msg('lt', 'db', 'Ghi llm_calls: độ trễ, token, chi phí, trạng thái'); s.end()
    s.frag('opt', 'mô hình chính không cho kết quả đúng'); s.frag('loop', 'lần lượt từng mô hình dự phòng, cùng quy tắc'); s.msg('lt', 'm2', 'Gọi mô hình dự phòng', act=True); s.ret('m2', 'lt', 'Kết quả, lỗi hoặc hết giờ chờ'); s.off('m2'); s.self_('lt', 'Kiểm tra JSON theo schema', 200); s.msg('lt', 'db', 'Ghi llm_calls'); s.end(); s.end()
    s.frag('alt', 'có kết quả đúng schema'); s.ret('lt', 'be', 'Kết quả, mô hình đã dùng'); s.els('mọi mô hình lỗi hoặc quá tổng thời gian chờ của lượt'); s.ret('lt', 'be', 'Báo lỗi, không có kết quả'); s.off('lt'); s.self_('be', 'Giữ câu nói để gửi lại, không tạo góp ý', 260); s.end(); s.save()
    # SD-05
    s = Seq('sd_05_tong_ket_goi_y', 'Biểu đồ tuần tự: kết thúc phiên, tổng kết và gợi ý', 'Tính tổng kết phiên khi kết thúc, rồi tính hồ sơ lỗi và gợi ý tình huống khi về trang chủ.', [NH, UD, BE, DB])
    s.msg('nh', 'ud', 'Bấm Kết thúc', act=True); s.frag('opt', 'còn mốc chưa đạt'); s.ret('ud', 'nh', 'Hỏi xác nhận'); s.msg('nh', 'ud', 'Chọn Kết thúc'); s.end(); s.msg('ud', 'be', 'Kết thúc phiên', act=True)
    s.frag('break', 'phiên chưa có lượt nói'); s.ret('be', 'ud', 'Không có tổng kết'); s.ret('ud', 'nh', 'Trang chủ'); s.end()
    s.msg('be', 'db', 'Đọc lượt nói, góp ý, lỗi', act=True); s.ret('db', 'be', 'Dữ liệu của phiên'); s.off('db'); s.self_('be', 'Tính điểm 4 tiêu chí, lỗi lặp lại, mốc đã đạt', 160); s.msg('be', 'db', 'Lưu tổng kết, ngày học, đóng phiên'); s.ret('be', 'ud', 'Tổng kết phiên'); s.off('be'); s.ret('ud', 'nh', 'Màn tổng kết')
    s.msg('nh', 'ud', 'Về trang chủ'); s.msg('ud', 'be', 'Lấy gợi ý tình huống', act=True); s.msg('be', 'db', 'Đọc hồ sơ, lỗi các phiên gần nhất, tình huống', act=True); s.ret('db', 'be', 'Dữ liệu tính gợi ý'); s.off('db'); s.self_('be', 'Tính hồ sơ lỗi, chọn tình huống theo luật', 160); s.msg('be', 'db', 'Lưu gợi ý kèm lý do')
    s.ret('be', 'ud', '1–2 tình huống kèm lý do'); s.off('be'); s.ret('ud', 'nh', 'Trang chủ có gợi ý mới'); s.off('ud'); s.save()
    # SD-06
    s = Seq('sd_06_sua_tinh_huong', 'Biểu đồ tuần tự: quản trị viên sửa tình huống', 'Kiểm tra quyền admin, tải biểu mẫu, kiểm tra dữ liệu, lưu và ghi nhật ký.', [('qt', 'Quản trị viên', 1), ('web', 'Web quản trị'), BE, DB])
    s.msg('qt', 'web', 'Chọn tình huống cần sửa', act=True); s.msg('web', 'be', 'Lấy tình huống', act=True); s.self_('be', 'Kiểm tra phiên và vai trò admin', 150)
    s.frag('break', 'hết phiên hoặc không phải admin'); s.ret('be', 'web', 'Từ chối (401 hoặc 403)'); s.ret('web', 'qt', 'Màn đăng nhập'); s.end()
    s.msg('be', 'db', 'Đọc tình huống', act=True); s.ret('db', 'be', 'Nội dung tình huống'); s.off('db'); s.ret('be', 'web', 'Nội dung tình huống'); s.off('be'); s.ret('web', 'qt', 'Biểu mẫu đã điền sẵn')
    s.msg('qt', 'web', 'Sửa nội dung, chọn Lưu'); s.msg('web', 'be', 'Lưu tình huống', act=True); s.self_('be', 'Kiểm tra quyền và dữ liệu nhập', 150)
    s.frag('alt', 'dữ liệu hợp lệ'); s.msg('be', 'db', 'Lưu tình huống, ghi nhật ký quản trị'); s.ret('be', 'web', 'Đã lưu'); s.ret('web', 'qt', 'Danh sách đã cập nhật')
    s.els('thiếu trường bắt buộc hoặc dưới 2 mốc'); s.ret('be', 'web', 'Lỗi theo từng trường'); s.ret('web', 'qt', 'Báo lỗi tại trường sai'); s.end(); s.off('be', 'web'); s.save()

if __name__ == '__main__':
    use_cases(); tuan_tu(); print()
