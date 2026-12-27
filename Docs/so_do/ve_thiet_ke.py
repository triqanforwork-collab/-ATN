"""Vẽ sơ đồ thành phần (PB-17) và ERD (PB-18) ra SVG, cùng phong cách với ve_uml.py.
Chạy: python ve_thiet_ke.py, rồi python xuat_anh.py <tên file in ra màn hình>
ERD đọc thẳng backend/db/schema.sql: tên cột, kiểu, khóa và bản số không gõ tay ở đây.
Script dừng nếu bỏ sót khóa ngoại, đường nối cắt qua ô khác hoặc cắt nhau, chữ tràn ô.
"""
import pathlib, re
from ve_uml import FILL, INK, Svg, balance, tw, wrap

SCHEMA = pathlib.Path(__file__).parents[2] / 'backend' / 'db' / 'schema.sql'

# ---------- đọc lược đồ ----------
def doc_schema(sql=None):
    """tên bảng -> {desc, cols: {cột: {type, null, pk, uq, fk, on_delete, check, default, desc}}, unique, checks}"""
    sql = sql or SCHEMA.read_text(encoding='utf-8'); out = {}
    for m in re.finditer(r'^-- ([^\n]+)\nCREATE TABLE (\w+) \(\n(.*?)^\);', sql, re.M | re.S):
        t = out[m[2]] = dict(desc=m[1], cols={}, unique=[], checks=[])
        for ln in m[3].splitlines():
            if g := re.match(r'    (PRIMARY KEY|UNIQUE|CHECK) \((.+)\),?$', ln):
                names = g[2].split(', ')
                if g[1] == 'PRIMARY KEY':
                    for n in names: t['cols'][n].update(pk=True, null=False)
                elif g[1] == 'UNIQUE': t['unique'].append(names)
                else: t['checks'].append(g[2])
                continue
            g = re.match(r'    (\w+)\s+(numeric\(\d+, \d+\)|\w+(?:\[\])?)(.*?),?\s+-- (.+)$', ln); assert g, ('không đọc được dòng', ln)
            rest = g[3]; fk = re.search(r'REFERENCES (\w+)(?: ON DELETE (CASCADE|SET NULL))?', rest); pk = 'PRIMARY KEY' in rest
            ck = re.search(r'CHECK \((.+)\)', rest); df = re.search(r"DEFAULT (\(.+\)::\w+|\S+)", rest)
            t['cols'][g[1]] = dict(type=g[2], null=not pk and 'NOT NULL' not in rest, pk=pk, uq='UNIQUE' in rest, fk=fk and fk[1], on_delete=fk and (fk[2] or 'NO ACTION'),
                                   check=ck and ck[1], default=df and df[1], identity='IDENTITY' in rest, desc=g[4])
    assert len(out) == sql.count('CREATE TABLE'), 'thiếu dòng mô tả ngay trên CREATE TABLE'
    return out
DB = doc_schema()

def ban_so(child, col):
    """Bản số hai đầu một khóa ngoại: (đầu bảng con, đầu bảng cha)"""
    c = DB[child]['cols'][col]; one = c['uq'] or [n for n, x in DB[child]['cols'].items() if x['pk']] == [col]
    return '01' if one else '0n', '01' if c['null'] else '1'

# ---------- vẽ và kiểm tra ----------
class Hinh(Svg):
    def __init__(s, *a): super().__init__(*a); s.box, s.seg = {}, []
    def o(s, key, x, y, w, h, fill=FILL, dash=False):
        s.box[key] = (x, y, w, h)
        s.add(1, f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="4" fill="{fill}" stroke="{INK}" stroke-width="1.4"' + (' stroke-dasharray="5 3"' if dash else '') + '/>')
    def chu(s, x, y, t, size, maxw, anchor='start', bold=False, layer=2):
        assert tw(t, size, bold) <= maxw, (s.name, 'chữ tràn ô', t, round(tw(t, size, bold)), maxw); s.text(layer, x, y, [t], size, anchor, bold)
    def noi(s, pts, a, b, ends=('', ''), arrow=False):
        """Đường gấp khúc vuông góc, góc bo 8; ends: bản số ở điểm đầu và điểm cuối"""
        for p, q in zip(pts, pts[1:]): assert p[0] == q[0] or p[1] == q[1], (s.name, 'đường chéo', a, b); s.seg.append((p, q, a, b))
        d = f'M{pts[0][0]} {pts[0][1]}'
        dai = [abs(q[0] - p[0]) + abs(q[1] - p[1]) for p, q in zip(pts, pts[1:])]; dai[0] -= 20 * bool(ends[0]); dai[-1] -= 20 * bool(ends[1])  # chừa 20 cho chân quạ
        for n, (p, q, r) in enumerate(zip(pts, pts[1:], pts[2:])):
            u = lambda m, n: ((n[0] > m[0]) - (n[0] < m[0]), (n[1] > m[1]) - (n[1] < m[1])); i, j = u(p, q), u(q, r)
            k = max(2, min(8, dai[n], dai[n + 1]))
            d += f'L{q[0] - i[0] * k} {q[1] - i[1] * k}Q{q[0]} {q[1]} {q[0] + j[0] * k} {q[1] + j[1] * k}'
        s.add(1, f'<path d="{d}L{pts[-1][0]} {pts[-1][1]}" fill="none" stroke="{INK}" stroke-width="1.3"' + (' marker-end="url(#day)"' if arrow else '') + '/>')
        for e, p, q in ((ends[0], pts[0], pts[1]), (ends[1], pts[-1], pts[-2])): s.chan(e, p, q)
    def chan(s, e, p, q):
        """Ký hiệu chân quạ tại p, đường đi về phía q: 1 = đúng một, 01 = không hoặc một, 0n = không hoặc nhiều"""
        if not e: return
        dx, dy = (q[0] > p[0]) - (q[0] < p[0]), (q[1] > p[1]) - (q[1] < p[1]); at = lambda a, b: f'{p[0] + dx * a - dy * b} {p[1] + dy * a + dx * b}'
        L = lambda a, b, c, d: f'M{at(a, b)}L{at(c, d)}'
        path = L(12, 0, 0, 6) + L(12, 0, 0, -6) if e[-1] == 'n' else L(7, -6, 7, 6) + (L(12, -6, 12, 6) if e == '1' else '')
        s.add(1, f'<path d="{path}" fill="none" stroke="{INK}" stroke-width="1.3"/>')
        if e[0] == '0': c = at(16, 0).split(); s.add(1, f'<circle cx="{c[0]}" cy="{c[1]}" r="4" fill="#fff" stroke="{INK}" stroke-width="1.3"/>')
    def chu_giai(s, h, khoa=False):
        """Dòng chú giải ở đáy hình: nhãn khóa (khi khoa=True) và ba ký hiệu bản số"""
        x, y = 12, h - 13
        for dau, chu in (('PK', 'khóa chính'), ('FK', 'khóa ngoại'), ('UQ', 'duy nhất'), ('', 'được để trống')) if khoa else ():
            if dau: s.text(2, x, y, [dau], 9.5, 'start', True); x += tw(dau, 9.5, True) + 4
            else: s.add(2, f'<circle cx="{x + 4}" cy="{y}" r="3" fill="none" stroke="{INK}" stroke-width="1.1"/>'); x += 12
            s.text(2, x, y, [chu], 11, 'start'); x += tw(chu, 11) + 11
        for e, chu in (('1', 'đúng một'), ('01', 'không hoặc một'), ('0n', 'không hoặc nhiều')):
            s.add(1, f'<path d="M{x} {y}H{x + 26}" stroke="{INK}" stroke-width="1.3"/>'); s.chan(e, (x + 26, y), (x, y)); s.text(2, x + 32, y, [chu], 11, 'start'); x += tw(chu, 11) + 43
        assert x - 11 <= 680, (s.name, 'chú giải tràn khung', x - 11)
    def save(s, w, h):
        err = []; rng = lambda p, q, i: (min(p[i], q[i]), max(p[i], q[i]))
        for p, q, a, b in s.seg:
            (x0, x1), (y0, y1) = rng(p, q, 0), rng(p, q, 1)
            for k, (x, y, bw, bh) in s.box.items():
                m = -1 if k in (a, b) else 3  # chạm mép ô của chính mình thì được, đi vào trong thì không
                if x0 < x + bw + m and x1 > x - m and y0 < y + bh + m and y1 > y - m: err.append(f'đường {a}–{b} cắt {k}')
        for i, (p, q, a, b) in enumerate(s.seg):
            for r, t, c, d in s.seg[i + 1:]:
                if (a, b) == (c, d) and (q == r or p == t): continue
                (x0, x1), (y0, y1), (u0, u1), (v0, v1) = rng(p, q, 0), rng(p, q, 1), rng(r, t, 0), rng(r, t, 1); g = 10 if (p[0] == q[0]) == (r[0] == t[0]) else 0
                if x0 < u1 + g and u0 < x1 + g and y0 < v1 + g and v0 < y1 + g: err.append(f'đường {a}–{b} chạm hoặc sát đường {c}–{d}')
        for k, (x, y, bw, bh) in s.box.items():
            if x < 0 or y < 0 or x + bw > w or y + bh > h: err.append(f'{k} ra ngoài khung')
        assert not err, (s.name, err); super().save(w, h)

# ---------- ERD ----------
FS, RH, HH = 11.5, 17, 24
def rong(t, cols):
    c = DB[t]['cols']; return max(max(tw(n, FS, c[n]['pk']) for n in cols) + max(tw(c[n]['type'], FS) for n in cols) + 74, tw(t, 12.5, True) + 20)

class Erd(Hinh):
    def __init__(s, *a): super().__init__(*a); s.y, s.hien = {}, {}
    def bang(s, t, x, y, w, cols=None):
        """cols: chỉ hiện vài cột (bảng vẽ đủ ở hình khác, viền đứt)"""
        c = DB[t]['cols']; show = cols or list(c); assert rong(t, show) <= w, (t, 'cần rộng', round(rong(t, show))); h = HH + RH * (len(show) + bool(cols))
        s.box[t] = (x, y, w, h); s.hien[t] = show; net = f'stroke="{INK}" stroke-width="1.4"' + (' stroke-dasharray="5 3"' if cols else '')
        s.add(1, f'<path d="M{x} {y + HH}V{y + 4}a4 4 0 0 1 4-4H{x + w - 4}a4 4 0 0 1 4 4V{y + HH}z" fill="{FILL}"/><path d="M{x} {y + HH}H{x + w}" {net}/><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="4" fill="none" {net}/>')
        s.text(2, x + w / 2, y + HH / 2, [t], 12.5, bold=True)
        for i, n in enumerate(show):
            k = c[n]; yy = y + HH + RH * (i + .5); s.y[t, n] = yy; f = ' '.join(z for z, on in (('PK', k['pk']), ('FK', k['fk']), ('UQ', k['uq'])) if on)
            s.text(2, x + 6, yy, [f], 9.5, 'start', True); s.text(2, x + 40, yy, [n], FS, 'start', k['pk']); s.text(2, x + w - 20, yy, [k['type']], FS, 'end')
            if k['null']: s.add(2, f'<circle cx="{x + w - 10}" cy="{yy}" r="3" fill="none" stroke="{INK}" stroke-width="1.1"/>')
        if cols: s.text(2, x + 40, y + h - RH / 2, ['…'], FS, 'start')
    def fk(s, t, n, side='L', to='R', at=None, lane=None):
        """Khóa ngoại t.n: rời bảng con ở mép side, vào bảng cha ở mép to tại độ cao at (mặc định đi thẳng); lane: x của đoạn dọc"""
        p = DB[t]['cols'][n]['fk']; x, y, w, h = s.box[t]; X, Y, W, H = s.box[p]; y0 = s.y[t, n]; a = (x if side == 'L' else x + w, y0)
        b = (X if to == 'L' else X + W, y0 if at is None else at); assert Y + 4 <= b[1] <= Y + H - 4, (t, n, 'không chạm bảng cha', b[1], Y, Y + H)
        s.noi([a, b] if lane is None else [a, (lane, y0), (lane, b[1]), b], t, p, ban_so(t, n)); s.xong = getattr(s, 'xong', set()) | {(t, n)}
    def save(s, w, h):
        can = {(t, n) for t, show in s.hien.items() for n in show if DB[t]['cols'][n]['fk'] in s.box}; assert s.xong == can, (s.name, 'khóa ngoại chưa vẽ', can ^ s.xong)
        thieu = [(t, n) for t, show in s.hien.items() if len(show) == len(DB[t]['cols']) for n in show if DB[t]['cols'][n]['fk'] and DB[t]['cols'][n]['fk'] not in s.box]
        assert not thieu, (s.name, 'bảng cha chưa có trong hình', thieu)
        s.chu_giai(h, True)
        super().save(w, h)

MO_TA = dict(users='tài khoản', study_days='ngày có học', recommendations='gợi ý tình huống', learning_progress='tiến độ ôn tập', learning_items='bài, chủ điểm, âm', scenarios='tình huống',
             sessions='phiên luyện', prompt_versions='phiên bản prompt', turns='lượt nói', llm_calls='lời gọi LLM', errors='lỗi ngữ pháp', feedback='kết quả phân tích', vocab_usage='từ mục tiêu đã dùng',
             system_settings='cấu hình', admin_audit_log='nhật ký quản trị')
QUAN_TRI = {('prompt_versions', 'created_by'), ('feedback', 'flagged_by'), ('system_settings', 'updated_by'), ('admin_audit_log', 'admin_id')}  # khóa ngoại "ai làm", không vẽ ở hình tổng quát

def erd_tong_quat():
    s = Hinh('erd_tong_quat', 'Sơ đồ thực thể liên kết tổng quát', 'Mười lăm bảng của cơ sở dữ liệu WeeSay và bản số của các quan hệ giữa chúng.')
    W, H, GX, GY = 126, 44, 52, 44
    luoi = [[None, 'study_days'], ['recommendations', 'users', 'learning_progress', 'learning_items'], ['scenarios', 'sessions', 'prompt_versions'],
            [None, 'turns', 'llm_calls', 'system_settings'], ['errors', 'feedback', 'vocab_usage', 'admin_audit_log']]
    pos = {t: (c, r) for r, hang in enumerate(luoi) for c, t in enumerate(hang) if t}; assert set(pos) == set(DB)
    for t, (c, r) in pos.items():
        x, y = 10 + c * (W + GX), 10 + r * (H + GY); s.o(t, x, y, W, H); s.chu(x + W / 2, y + 15, t, 12.5, W - 8, 'middle', True); s.chu(x + W / 2, y + 31, MO_TA[t], 12, W - 8, 'middle')
    ve = {}
    for t in DB:
        for n, k in DB[t]['cols'].items():
            if k['fk'] and (t, n) not in QUAN_TRI: ve.setdefault((t, k['fk']), []).append(n)
    for (t, p), ns in ve.items():
        (c, r), (c1, r1) = pos[t], pos[p]; assert abs(c - c1) + abs(r - r1) == 1, (t, p, 'không kề nhau'); x, y, *_ = s.box[t]; X, Y, *_ = s.box[p]
        for i, n in enumerate(ns):
            o = (i - (len(ns) - 1) / 2) * 20
            pts = [(x + W / 2 + o, y + (H if r1 > r else 0)), (X + W / 2 + o, Y + (0 if r1 > r else H))] if c == c1 else [(x + (W if c1 > c else 0), y + H / 2 + o), (X + (0 if c1 > c else W), Y + H / 2 + o)]
            s.noi(pts, t, p, ban_so(t, n))
    s.chu_giai(4 * (H + GY) + H + 44); s.save(3 * (W + GX) + W + 20, 4 * (H + GY) + H + 44)

def erd_chi_tiet():
    W, L, R = 266, 34, 380  # hai cột bảng; đường nối dọc đi ở lề trái x = 10, khe giữa và lề phải x = 670
    s = Erd('erd_luyen_noi', 'ERD: luyện nói', 'Các bảng tình huống, phiên luyện, lượt nói, gợi ý và khóa ngoại giữa chúng.')
    s.bang('recommendations', L, 10, W); s.bang('scenarios', L, 160, W); s.bang('prompt_versions', L, 482, W, ['id', 'kind', 'version'])
    s.bang('users', R, 27, W, ['id', 'full_name']); s.bang('sessions', R, 126, W); s.bang('turns', R, 414, W); y = lambda t: s.y[t, 'id']
    s.fk('recommendations', 'user_id', 'R', 'L'); s.fk('recommendations', 'scenario_id', 'L', 'L', y('scenarios'), 10); s.fk('sessions', 'user_id', 'R', 'R', y('users'), 670)
    s.fk('sessions', 'scenario_id'); s.fk('sessions', 'roleplay_prompt_id', 'L', 'R', y('prompt_versions') - 7, 340); s.fk('sessions', 'analysis_prompt_id', 'L', 'R', y('prompt_versions') + 7, 356)
    s.fk('turns', 'session_id', 'R', 'R', 364, 670); s.save(680, 642)

    s = Erd('erd_danh_gia', 'ERD: đánh giá và lời gọi LLM', 'Các bảng kết quả phân tích, lỗi, từ đã dùng, lời gọi LLM, phiên bản prompt và khóa ngoại giữa chúng.')
    s.bang('turns', L, 27, W, ['id', 'transcript']); s.bang('feedback', L, 126, W); s.bang('errors', L, 361, W); s.bang('vocab_usage', L, 545, W)
    s.bang('llm_calls', R, 10, W); s.bang('prompt_versions', R, 268, W); s.bang('users', R, 458, W, ['id', 'full_name'])
    s.fk('feedback', 'turn_id', 'L', 'L', y('turns'), 10); s.fk('llm_calls', 'turn_id'); s.fk('llm_calls', 'prompt_version_id', 'R', 'R', y('prompt_versions'), 670)
    s.fk('errors', 'turn_id', 'L', 'L', 318, 10); s.fk('vocab_usage', 'turn_id', 'R', 'R', 320, 326); s.fk('feedback', 'flagged_by', 'R', 'L', y('users'), 352); s.fk('prompt_versions', 'created_by', 'R', 'R', y('users'), 670)
    s.save(680, 637)

    s = Erd('erd_tai_khoan', 'ERD: tài khoản, ôn tập, quản trị', 'Các bảng tài khoản, lộ trình ôn tập, tiến độ, ngày học, cấu hình, nhật ký quản trị và khóa ngoại giữa chúng.')
    s.bang('users', L, 10, W); s.bang('learning_items', L, 483, W)
    s.bang('study_days', R, 10, W); s.bang('learning_progress', R, 88, W); s.bang('system_settings', R, 268, W); s.bang('admin_audit_log', R, 380, W)
    for t, n in (('study_days', 'user_id'), ('learning_progress', 'user_id'), ('system_settings', 'updated_by'), ('admin_audit_log', 'admin_id')): s.fk(t, n)
    s.fk('learning_progress', 'item_id', 'R', 'R', 607, 670); s.save(680, 694)

# ---------- sơ đồ thành phần ----------
class Tp(Hinh):
    def tp(s, key, x, y, w, h, ten, mo_ta='', ngoai=False):
        """Thành phần UML: tên đậm, mô tả bên dưới, biểu tượng ở góc phải; ngoai: dịch vụ không thuộc hệ thống, viền đứt"""
        s.o(key, x, y, w, h, '#fff' if ngoai else FILL, ngoai); X, Y = x + w - 19, y + 6
        s.add(2, f'<g fill="#fff" stroke="{INK}" stroke-width="1.1"><rect x="{X}" y="{Y}" width="12" height="14"/><rect x="{X - 3}" y="{Y + 3}" width="6" height="3"/><rect x="{X - 3}" y="{Y + 8}" width="6" height="3"/></g>')
        t = wrap(ten, 13, w - 46, True); m = balance(mo_ta, 12, w - 16) if mo_ta else []; y0 = y + (h - 15.6 * len(t) - 14.4 * len(m)) / 2
        assert y0 >= y + 4, (s.name, ten, 'cần cao thêm', y + 4 - y0)
        s.text(2, x + w / 2, y0 + 7.8 * len(t), t, 13, bold=True)
        if m: s.text(2, x + w / 2, y0 + 15.6 * len(t) + 7.2 * len(m), m, 12); assert max(tw(z, 12) for z in m) <= w - 12, ten
    def vung(s, x, y, w, h, ten): s.add(0, f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="6" fill="none" stroke="{INK}" stroke-width="1" stroke-opacity=".55"/>'); s.text(0, x + 10, y + 13, [ten], 12, 'start', True)
    def ten_duong(s, x, y, t, anchor='middle'): s.text(3, x, y, t.split('\n'), 11.5, anchor, bg=True)

def tp_he_thong():
    s = Tp('tp_he_thong', 'Sơ đồ thành phần của hệ thống', 'Ứng dụng người học và web quản trị gọi backend; backend dùng cơ sở dữ liệu, kho tệp ghi âm và các dịch vụ ngoài.')
    s.vung(6, 10, 164, 458, 'Phía người dùng'); s.vung(226, 86, 228, 382, 'Máy chủ'); s.vung(510, 10, 164, 458, 'Dịch vụ ngoài')
    s.tp('app', 14, 34, 148, 106, 'Ứng dụng người học', 'Flutter, Android và iOS'); s.tp('may', 14, 204, 148, 78, 'Dịch vụ giọng nói của máy', 'đọc lời đáp, nghe một từ', True); s.tp('web', 14, 344, 148, 78, 'Web quản trị', 'Flutter web')
    s.tp('be', 236, 112, 208, 260, 'Backend', 'Python, FastAPI:\nxác thực, điều phối hội thoại, đánh giá, gợi ý, ôn tập, quản trị'); s.tp('db', 236, 404, 100, 56, 'Cơ sở dữ liệu', 'PostgreSQL 16'); s.tp('tep', 344, 404, 100, 56, 'Kho tệp ghi âm')
    s.tp('gg', 518, 34, 148, 54, 'Đăng nhập Google', '', True); s.tp('sms', 518, 128, 148, 54, 'Dịch vụ email/SMS', '', True); s.tp('stt', 518, 230, 148, 62, 'Groq API', 'Whisper large-v3-turbo', True)
    s.tp('llm', 518, 340, 148, 112, 'Dịch vụ LLM', 'Gemini 3.5 Flash-Lite;\ndự phòng: GPT-6 Luna, Claude Haiku 5.5', True)
    for a, b, y, x, t in (('app', 'gg', 61, 340, 'đăng nhập'), ('app', 'be', 126, 198, 'REST'), ('web', 'be', 358, 198, 'REST'), ('be', 'sms', 155, 482, 'mã OTP'), ('be', 'stt', 261, 482, 'âm thanh'), ('be', 'llm', 358, 482, 'prompt')):
        s.noi([(s.box[a][0] + s.box[a][2], y), (s.box[b][0], y)], a, b, arrow=True); s.ten_duong(x, y - 13, t)
    s.noi([(88, 140), (88, 204)], 'app', 'may', arrow=True)
    for b, x, t in (('db', 286, 'SQL'), ('tep', 394, 'đọc, ghi')): s.noi([(x, 372), (x, 404)], 'be', b, arrow=True); s.ten_duong(x + 10, 387, t, 'start')
    s.save(680, 478)

def tp_backend():
    s = Tp('tp_backend', 'Sơ đồ thành phần bên trong backend', 'Tầng API, năm nhóm xử lý nghiệp vụ, thành phần nhận dạng giọng nói, lớp trung gian LLM và tầng truy cập dữ liệu.')
    s.tp('api', 10, 10, 660, 56, 'API (FastAPI)', 'kiểm tra JWT, quyền admin, tần suất gọi; kiểm tra dữ liệu vào bằng Pydantic')
    s.vung(10, 102, 660, 142, 'Xử lý nghiệp vụ')
    for i, (k, ten, mo_ta) in enumerate((('tk', 'Tài khoản', 'đăng ký,\nđăng nhập,\nmã OTP, đồng ý\nxử lý dữ liệu'), ('ht', 'Hội thoại', 'điều phối một lượt nói, lưu góp ý'), ('gy', 'Tổng kết và gợi ý', 'điểm phiên,\nhồ sơ lỗi, luật gợi ý'),
                                        ('ot', 'Ôn tập', 'lộ trình, tiến độ, chuỗi ngày học'), ('qt', 'Quản trị', 'nội dung,\nngười dùng,\nsố liệu, cấu hình'))): s.tp(k, 20 + 130 * i, 128, 120, 104, ten, mo_ta)
    s.tp('stt', 10, 300, 186, 92, 'Nhận dạng giọng nói', 'gọi Groq, tính độ trôi chảy từ mốc thời gian'); s.tp('llm', 220, 300, 212, 92, 'Lớp trung gian LLM', 'reply(), analyze(): thời gian chờ, thử lại, mô hình dự phòng, ghi llm_calls'); s.tp('dl', 468, 300, 202, 92, 'Truy cập dữ liệu', 'đọc, ghi PostgreSQL và tệp ghi âm')
    s.noi([(340, 66), (340, 102)], 'api', 'vùng', arrow=True); s.noi([(176, 232), (176, 300)], 'ht', 'stt', arrow=True); s.noi([(244, 232), (244, 300)], 'ht', 'llm', arrow=True)
    s.noi([(569, 244), (569, 300)], 'vùng', 'dl', arrow=True); s.noi([(432, 346), (468, 346)], 'llm', 'dl', arrow=True); s.save(680, 402)

if __name__ == '__main__':
    tp_he_thong(); tp_backend(); erd_tong_quat(); erd_chi_tiet(); print()
