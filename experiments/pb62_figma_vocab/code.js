// PB-62: vẽ lại mockup từ vựng (LEARN-01..06a, ACC-01b) trong file Figma WeeSay cho khớp app.
// Chạy trong Figma desktop: Plugins → Development → Import plugin from manifest… → chọn manifest.json.
// Hoặc chạy thân hàm main() qua công cụ use_figma của Figma MCP. Gói Starter rất ít lượt gọi: gửi lệnh vẽ này
// trước tiên, đừng tốn lượt đọc file để kiểm tra (mã nút đã đối chiếu với file ngày 26/12/2026).
// Chạy lại nhiều lần được: khung có sẵn thì vẽ đè, không tạo bản trùng.
// Mã nút (vd '42:79') là của file TSfKMIgJf5YuuRQGrnnFB5, chỉ dùng cho file đó.
async function main() {
const pg = await figma.getNodeByIdAsync('13:169');
await figma.setCurrentPageAsync(pg);
await Promise.all([...['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'].map(s => figma.loadFontAsync({ family: 'Nunito', style: s })), figma.loadFontAsync({ family: 'Noto Sans', style: 'Regular' })]);

// ---------- hàm dựng hình
const vars = {}; for (const v of await figma.variables.getLocalVariablesAsync('COLOR')) vars[v.name.replace('color/', '')] = v;
// Đặt sẵn màu thật của biến vào nền: khung cũ đã gắn đúng biến đó thì Figma không tính lại màu, để nền đen là hiện đen
const rgb = v => { const x = Object.values(v.valuesByMode)[0]; return x.type === 'VARIABLE_ALIAS' ? rgb(Object.values(vars).find(w => w.id === x.id)) : { r: x.r, g: x.g, b: x.b }; };
const P = n => figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: rgb(vars[n]) }, 'color', vars[n]);
const styleBy = {}; for (const s of await figma.getLocalTextStylesAsync()) { const k = s.fontSize + s.fontName.style; styleBy[k] = styleBy[k] || s.id; }
const N = {}; const get = async id => N[id] || (N[id] = await figma.getNodeByIdAsync(id));
const T = async (ch, size, st, color, o = {}) => {
  const t = figma.createText();
  t.fontName = { family: o.ipa ? 'Noto Sans' : 'Nunito', style: st };
  t.characters = ch;
  if (styleBy[size + st] && !o.ipa) await t.setTextStyleIdAsync(styleBy[size + st]); else t.fontSize = size;
  t.fills = [P(color)]; t.name = o.name || ch;
  if (o.lh) t.lineHeight = { unit: 'PERCENT', value: o.lh };
  if (o.center) t.textAlignHorizontal = 'CENTER';
  if (o.w) { t.textAutoResize = 'HEIGHT'; t.resize(o.w, t.height); }
  return t;
};
const fillH = new Set(); const F = n => { fillH.add(n.id); return n; }; // F(n): n rộng hết khung cha
const box = (dir, o, kids = []) => {
  const f = figma.createFrame(); f.layoutMode = dir; f.name = o.name || 'Khối'; f.clipsContent = false;
  f.fills = o.fill ? [P(o.fill)] : [];
  if (o.stroke) { f.strokes = [P(o.stroke)]; f.strokeWeight = 2; f.strokeAlign = 'INSIDE'; }
  f.cornerRadius = o.r || 0;
  const p = o.p || [0, 0, 0, 0]; f.paddingTop = p[0]; f.paddingRight = p[1]; f.paddingBottom = p[2]; f.paddingLeft = p[3];
  f.itemSpacing = o.gap || 0; f.primaryAxisAlignItems = o.main || 'MIN'; f.counterAxisAlignItems = o.cross || 'MIN';
  for (const k of kids) f.appendChild(k);
  f.layoutSizingHorizontal = 'HUG'; f.layoutSizingVertical = 'HUG';
  if (o.w || o.h) f.resize(o.w || f.width, o.h || f.height);
  f.layoutSizingHorizontal = o.w ? 'FIXED' : 'HUG'; f.layoutSizingVertical = o.h ? 'FIXED' : 'HUG';
  for (const k of kids) if (fillH.has(k.id)) k.layoutSizingHorizontal = 'FILL';
  return f;
};
const tint = (n, c) => {
  for (const v of n.findAll(x => !['INSTANCE', 'FRAME', 'GROUP'].includes(x.type))) {
    if ('fills' in v && Array.isArray(v.fills) && v.fills.length) v.fills = [P(c)];
    if ('strokes' in v && v.strokes.length) v.strokes = [P(c)];
  }
  return n;
};
const icon = async (id, size, c) => { const i = (await get(id)).createInstance(); i.resize(size, size); return tint(i, c); };
const inst = async (setId, variant, props = {}) => {
  const s = await get(setId), d = s.componentPropertyDefinitions;
  const i = s.children.find(c => c.name.endsWith('=' + variant)).createInstance(), m = {};
  for (const [k, v] of Object.entries(props)) m[Object.keys(d).find(x => x.split('#')[0] === k)] = v;
  i.setProperties(m); return i;
};
const btn = async (label, kind = 'Chính', w = 350) => { const b = await inst('42:79', kind, { 'Nhãn': label }); b.name = 'Nút · ' + label; b.resize(w, 59); return b; };
const cat = async (yay, h) => { const c = (await get(yay ? '42:65' : '42:64')).createInstance(); c.rescale(h / c.height); return c; };
const bars = [];
const bar = (pct, h = 10, track = 'learn/track', fill = 'learn/leafGreen') => {
  const f = figma.createFrame(); f.name = 'Thanh tiến độ'; f.fills = [P(track)]; f.cornerRadius = 6; f.resize(100, h);
  if (pct > 0) { const r = figma.createRectangle(); r.name = 'Đã làm'; r.cornerRadius = 6; r.fills = [P(fill)]; r.resize(100 * pct, h); f.appendChild(r); bars.push([f, r, pct, h]); }
  return f;
};
const links = []; const go = (n, id) => { links.push([n, id]); return n; };
const put = (f, n, x, y) => { f.appendChild(n); n.x = x; n.y = y; return n; };
const status = async f => { const s = (await get('21:239')).createInstance(); s.fills = []; return put(f, s, 0, 0); };
const setText = async (id, ch) => {
  const t = await get(id);
  for (const g of t.getStyledTextSegments(['fontName'])) await figma.loadFontAsync(g.fontName);
  t.characters = ch; return t;
};

// ---------- khung màn
const sec = await get('25:2084'); sec.resizeWithoutConstraints(6810, sec.height);
const S = {};
for (const [k, id, name, x] of [['02', '25:1860', 'Lộ trình đồng cỏ', 1410], ['03', '25:1941', 'Bảng chọn bước', 1860], ['04', '25:2016', 'Học thẻ – mặt trước', 2310], ['04a', '25:2051', 'Học thẻ – mặt sau', 2760], ['04b', null, 'Học thẻ – sau khi bấm mic', 3210], ['04c', null, 'Đã xem hết thẻ', 3660], ['05', null, 'Luyện tập – trả lời đúng', 4110], ['05a', null, 'Luyện tập – trả lời sai', 4560], ['05b', null, 'Xong bài', 5010], ['05c', null, 'Chưa đủ 80%', 5460], ['06', null, 'Nghe viết', 5910], ['06a', null, 'Nghe viết – đã kiểm tra', 6360]]) {
  let f = id ? await get(id) : sec.children.find(c => c.name.startsWith(`LEARN-${k} ·`));
  if (f) for (const c of [...f.children]) c.remove(); else { f = figma.createFrame(); sec.appendChild(f); }
  f.layoutMode = 'NONE'; f.name = `LEARN-${k} · ${name}`; f.resize(390, 844); f.fills = [P('white')]; f.clipsContent = true; f.x = x; f.y = 120;
  S[k] = f;
}

// ---------- LEARN-02 lộ trình
const scene = figma.createFrame(); scene.name = 'Lộ trình (cuộn được)'; scene.resize(390, 1286); scene.fills = [P('learn/meadow')];
put(S['02'], scene, 0, 0);
put(scene, (await get('42:66')).createInstance(), 0, 0); put(scene, await cat(false, 132), 23, 356);
const lessons = [['Đã xong', 'Chào hỏi', 'Đã xong', '42:62'], ['Đang học', 'Gia đình', '6/15 thẻ', '42:54'], ['Chưa mở', 'Số đếm', '16 từ', '42:58'], ['Chưa mở', 'Thời gian', '15 từ', '42:61'], ['Chưa mở', 'Đồ ăn', '16 từ', '21:69'], ['Chưa mở', 'Nhà cửa', '15 từ', '42:57']];
for (const [i, [st, a, b, ic]] of lessons.entries()) {
  const n = await inst('42:134', st, { 'Tên bài': a, 'Tiến độ': b, 'Biểu tượng': ic }); n.name = `Bài ${i + 1} · ${a}`;
  tint(n.findOne(x => x.type === 'INSTANCE' && x.parent.name === 'Nút tròn'), st === 'Chưa mở' ? 'learn/lockIcon' : 'white');
  put(scene, n, 390 * (i % 2 ? .695 : .305) - 75, 216 + i * 180 - 55);
  if (i === 1) go(n, S['03'].id);
}
const back = go(box('HORIZONTAL', { name: 'Nút quay lại', w: 44, h: 44, r: 22, fill: 'lightMint', main: 'CENTER', cross: 'CENTER' }, [await icon('21:39', 24, 'primaryGreen')]), '25:1409');
const header = box('HORIZONTAL', { name: 'Thẻ tiêu đề nổi', w: 358, r: 24, fill: 'white', p: [10, 18, 12, 10], gap: 10, cross: 'CENTER' }, [back, F(box('VERTICAL', { name: 'Chữ', gap: 4 }, [
  await T('Trình độ cơ bản', 18, 'ExtraBold', 'darkGreen'),
  F(box('HORIZONTAL', { name: 'Tiến độ', gap: 10, cross: 'CENTER' }, [F(bar(1 / 6)), await T('1/6 bài', 13, 'ExtraBold', 'primaryGreen')])),
]))]);
header.effects = [{ type: 'DROP_SHADOW', color: { r: .71, g: .878, b: .745, a: 1 }, offset: { x: 0, y: 5 }, radius: 0, spread: 0, visible: true, blendMode: 'NORMAL' }];
put(S['02'], header, 16, 48); await status(S['02']);
S['02'].overflowDirection = 'VERTICAL'; S['02'].numberOfFixedChildren = 2;

// ---------- LEARN-03 bảng chọn bước
const s3 = S['03']; put(s3, scene.clone(), 0, 0); put(s3, header.clone(), 16, 48); await status(s3);
const scrim = figma.createRectangle(); scrim.name = 'Lớp phủ tối'; scrim.resize(390, 844); scrim.fills = [{ type: 'SOLID', color: { r: 0, g: 0, b: 0 }, opacity: .54 }];
go(put(s3, scrim, 0, 0), S['02'].id);
const step = async (st, a, b, ic) => {
  const n = await inst('42:315', st, { 'Tên bước': a, 'Phụ đề': b, 'Biểu tượng': ic }); n.name = 'Bước · ' + a;
  tint(n.findOne(x => x.type === 'INSTANCE' && x.parent.name === 'Ô biểu tượng'), st === 'Khóa' ? 'learn/lockGrey' : 'white'); return n;
};
const sheet = box('VERTICAL', { name: 'Bảng chọn bước', w: 390, fill: 'white', p: [24, 20, 20, 20] }, [
  await T('Gia đình', 26, 'Black', 'darkGreen'), await T('Bài 2 · 15 từ', 15, 'Regular', 'textMuted'),
  box('VERTICAL', { name: 'Ba bước', gap: 12, p: [14, 0, 16, 0] }, [go(await step('Mở', 'Học thẻ', 'Đã xem 6/15 thẻ', '42:60'), S['04'].id), await step('Khóa', 'Luyện tập', '10 câu trắc nghiệm', '42:53'), await step('Khóa', 'Nghe viết', 'Nghe rồi gõ lại từ', '42:55')]),
  await T('Xem hết 15 thẻ để mở hai phần còn lại', 13, 'Bold', 'textMuted', { center: true, w: 350 }),
  box('VERTICAL', { name: 'Chân bảng', p: [12, 0, 0, 0] }, [go(await btn('Học tiếp'), S['04'].id)]),
]);
sheet.topLeftRadius = sheet.topRightRadius = 34; put(s3, sheet, 0, 844 - sheet.height);
const c3 = await cat(false, 120); put(s3, c3, 366 - c3.width, 844 - sheet.height - 120);

// ---------- phần đầu của một bước học
const topBar = async (f, pct, label) => {
  await status(f);
  const x = go(box('HORIZONTAL', { name: 'Nút đóng', w: 48, h: 48, main: 'CENTER', cross: 'CENTER' }, [await icon('21:150', 28, 'textMuted')]), S['02'].id);
  put(f, box('HORIZONTAL', { name: 'Đầu bước học', w: 390, p: [8, 20, 8, 8], gap: 8, cross: 'CENTER' }, [x, F(bar(pct)), await T(label, 16, 'ExtraBold', 'darkGreen')]), 0, 40);
};

// ---------- LEARN-04, 04a, 04b thẻ từ
const card = async (f, backSide, heard) => {
  await topBar(f, 6 / 15, '7/15');
  let mid;
  if (backSide) {
    const ex = await T('Her daughter likes music.', 18, 'Bold', 'darkGreen');
    ex.setRangeFontName(4, 12, { family: 'Nunito', style: 'Black' }); ex.setRangeFills(4, 12, [P('primaryGreen')]);
    mid = box('VERTICAL', { name: 'Nghĩa của từ', gap: 10, cross: 'CENTER' }, [
      box('HORIZONTAL', { name: 'Từ loại', r: 12, fill: 'white', p: [5, 14, 5, 14] }, [await T('danh từ', 13, 'Bold', 'primaryGreen')]),
      await T('con gái', 34, 'Black', 'darkGreen', { lh: 120 }),
      box('VERTICAL', { name: 'Vùng ví dụ', p: [14, 0, 0, 0] }, [box('HORIZONTAL', { name: 'Câu ví dụ', w: 310, r: 22, fill: 'white', p: [14, 6, 14, 18] }, [
        F(box('VERTICAL', { name: 'Chữ', gap: 4 }, [ex, await T('Con gái cô ấy thích âm nhạc.', 16, 'Regular', 'textMuted', { lh: 145 })])),
        box('HORIZONTAL', { name: 'Nút nghe câu', w: 48, h: 48, main: 'CENTER', cross: 'CENTER' }, [await icon('21:111', 24, 'primaryGreen')])])]),
    ]);
  } else {
    const kids = [await T('daughter', 44, 'Black', 'darkGreen'), await T('/ˈdɔːtə(r)/', 18, 'Regular', 'textMuted', { ipa: true })];
    if (heard) kids.push(box('VERTICAL', { name: 'Vùng kết quả', p: [24, 0, 0, 0] }, [box('HORIZONTAL', { name: 'Kết quả mic', w: 310, r: 20, fill: 'level/B1-bg', p: [14, 14, 14, 14], gap: 12, cross: 'CENTER' }, [
      await icon('42:56', 28, 'learn/amberText'),
      F(box('VERTICAL', { name: 'Chữ' }, [await T('Máy nghe thành “doctor”', 16, 'ExtraBold', 'learn/amberText'), await T('Nghe lại rồi thử lần nữa nhé', 14, 'Regular', 'learn/amberText', { lh: 140 })]))])]));
    kids.push(box('HORIZONTAL', { name: 'Nghe và nói', gap: 24, p: [24, 0, 0, 0] }, [await inst('42:564', 'Nghe', { 'Nhãn': heard ? 'Nghe lại' : 'Nghe' }), go(await inst('42:564', 'Nói', { 'Nhãn': heard ? 'Nói lại' : 'Nói' }), S['04b'].id)]));
    if (heard) links.pop(); // đang ở 04b rồi
    mid = box('VERTICAL', { name: 'Từ', gap: 4, cross: 'CENTER' }, kids);
  }
  const edge = backSide ? 'learn/cardBackEdge' : 'border';
  const face = go(box('VERTICAL', { name: backSide ? 'Mặt sau' : 'Mặt trước', w: 350, h: 634, r: 34, fill: backSide ? 'lightMint' : 'white', stroke: edge, p: [20, 20, 20, 20], main: 'SPACE_BETWEEN', cross: 'CENTER' }, [
    box('HORIZONTAL', { name: 'Khoảng trống', w: 10, h: 1 }), mid, await T(backSide ? 'Chạm vào thẻ để xem lại từ' : 'Chạm vào thẻ để xem nghĩa', 13, 'Bold', 'textMuted')]), S[backSide ? '04' : '04a'].id);
  put(f, box('VERTICAL', { name: 'Thẻ từ', w: 350, r: 34, fill: edge, p: [0, 0, 7, 0] }, [face]), 20, 112);
  put(f, box('HORIZONTAL', { name: 'Chân màn', gap: 14 }, [await btn('Trước', 'Viền', 168), go(await btn('Tiếp', 'Chính', 168), S['04c'].id)]), 20, 769);
};
await card(S['04'], false, false); await card(S['04a'], true, false); await card(S['04b'], false, true);

// ---------- LEARN-04c, 05b, 05c kết quả một bước
const result = async (f, yay, title, msg, stats, b1, to1, b2, to2) => {
  await status(f);
  const kids = [await cat(yay, 220), box('VERTICAL', { name: 'Chữ', w: 350, gap: 6, p: [24, 0, 0, 0], cross: 'CENTER' }, [await T(title, 28, 'Black', 'darkGreen', { center: true, w: 350 }), await T(msg, 16, 'Regular', 'textMuted', { center: true, w: 350, lh: 145 })])];
  if (stats.length) {
    const cells = [];
    for (const [a, b] of stats) cells.push(F(box('VERTICAL', { name: b, r: 24, fill: 'lightMint', p: [14, 8, 14, 8], cross: 'CENTER' }, [await T(a, 26, 'Black', 'primaryGreen'), await T(b, 13, 'Bold', 'textMuted')])));
    kids.push(box('VERTICAL', { name: 'Vùng điểm', p: [24, 0, 0, 0] }, [box('HORIZONTAL', { name: 'Điểm', w: 350, gap: 14 }, cells)]));
  }
  const col = box('VERTICAL', { name: 'Kết quả', w: 350, cross: 'CENTER' }, kids);
  put(f, col, 20, Math.round(369 - col.height / 2));
  go(put(f, await btn(b1), 20, 694), to1); go(put(f, await btn(b2, 'Viền'), 20, 765), to2);
};
await result(S['04c'], true, 'Đã xem hết 15 thẻ!', 'Giờ thử xem bạn nhớ được bao nhiêu từ nhé', [], 'Luyện tập ngay', S['05'].id, 'Về lộ trình', S['02'].id);
await result(S['05b'], true, 'Xong bài Gia đình!', 'Bài “Số đếm” đã mở', [['15', 'từ đã học'], ['9/10', 'câu đúng']], 'Về lộ trình', S['02'].id, 'Nghe viết bài này', S['06'].id);
await result(S['05c'], false, 'Cố thêm chút nữa nhé!', 'Đúng từ 80% để mở bài sau, làm lại bao nhiêu lần cũng được', [['6/10', 'câu đúng']], 'Làm lại', S['05'].id, 'Về lộ trình', S['02'].id);

// ---------- LEARN-05, 05a luyện tập
const feedback = async (f, right, title, note, label, to) => {
  const color = right ? 'primaryGreen' : 'learn/amberText', txt = [await T(title, 20, 'ExtraBold', color)];
  if (note) { const n = await T(note, 15, 'Regular', color); n.setRangeFontName(0, note.indexOf(' ·'), { family: 'Noto Sans', style: 'Regular' }); txt.push(n); }
  const p = box('VERTICAL', { name: 'Phản hồi', w: 390, fill: right ? 'lightMint' : 'level/B1-bg', p: [18, 20, 16, 20], gap: 16 }, [box('VERTICAL', { name: 'Chữ' }, txt), go(await btn(label), to)]);
  p.topLeftRadius = p.topRightRadius = 30; put(f, p, 0, 844 - p.height);
  if (right) { const c = await cat(true, 100); put(f, c, 372 - c.width, 844 - p.height - 48); }
};
const quiz = async (f, pct, label, ask, prompt, opts) => {
  await topBar(f, pct, label);
  const os = [];
  for (const [t, s] of opts) { const o = await inst('42:516', s || 'Thường', { 'Đáp án': t }); o.name = 'Đáp án · ' + t; os.push(o); }
  put(f, box('VERTICAL', { name: 'Câu hỏi', w: 350 }, [await T(ask, 16, 'Regular', 'textMuted', { lh: 145 }), await T(prompt, 32, 'Black', 'darkGreen'), box('VERTICAL', { name: 'Các đáp án', gap: 12, p: [14, 0, 0, 0] }, os)]), 20, 116);
};
// Số câu theo buildQuiz của app: câu lẻ cho nghĩa chọn từ, câu chẵn cho từ chọn nghĩa
await quiz(S['05'], .5, '5/10', 'Từ nào có nghĩa là', 'mẹ', [['father'], ['mother', 'Đúng'], ['sister'], ['aunt']]);
await feedback(S['05'], true, 'Đúng rồi!', null, 'Câu tiếp', S['05a'].id);
await quiz(S['05a'], .6, '6/10', 'Từ này nghĩa là gì', 'sister', [['bố mẹ'], ['anh trai, em trai', 'Sai'], ['em bé'], ['chị gái, em gái', 'Đúng']]);
await feedback(S['05a'], false, 'Đáp án: chị gái, em gái', null, 'Câu tiếp', S['05b'].id);

// ---------- LEARN-06, 06a nghe viết
const dictation = async (f, pct, typed, checked) => {
  await topBar(f, pct, '3/15');
  const cells = [];
  for (let k = 0; k < 6; k++) {
    const ch = typed[k], active = k === typed.length, kid = [];
    if (ch) kid.push(await T(ch, 26, 'Black', 'darkGreen'));
    else if (active) { const r = figma.createRectangle(); r.name = 'Con trỏ'; r.resize(2, 23); r.fills = [P('primaryGreen')]; kid.push(r); }
    cells.push(box('HORIZONTAL', { name: 'Ô chữ ' + (k + 1), w: 46, h: 55, r: 14, fill: ch ? 'lightMint' : 'white', stroke: ch || active ? 'learn/leafGreen' : 'border', main: 'CENTER', cross: 'CENTER' }, kid));
  }
  const play = box('VERTICAL', { name: 'Nút nghe từ', w: 200, r: 26, fill: 'learn/primaryLip', p: [0, 0, 5, 0] }, [F(box('HORIZONTAL', { name: 'Mặt nút', w: 200, h: 80, r: 26, fill: 'primaryGreen', main: 'CENTER', cross: 'CENTER' }, [await icon('21:111', 40, 'white')]))]);
  const slow = box('HORIZONTAL', { name: 'Nút nghe chậm', w: 200, h: 48, r: 18, fill: 'lightMint', gap: 8, main: 'CENTER', cross: 'CENTER' }, [await icon('42:59', 20, 'primaryGreen'), await T('Nghe chậm', 14, 'SemiBold', 'primaryGreen')]);
  put(f, box('VERTICAL', { name: 'Nghe viết', w: 350, cross: 'CENTER' }, [
    F(await T('Nghe rồi gõ lại từ', 26, 'Black', 'darkGreen')),
    box('VERTICAL', { name: 'Vùng nghe', p: [24, 0, 32, 0] }, [box('HORIZONTAL', { name: 'Mèo và nút nghe', w: 350, gap: 16, cross: 'CENTER' }, [await cat(false, 140), F(box('VERTICAL', { name: 'Nút nghe', gap: 12 }, [F(play), F(slow)]))])]),
    box('HORIZONTAL', { name: 'Các ô chữ', gap: 6, p: [0, 0, 12, 0] }, cells), await T('Từ này có 6 chữ cái', 13, 'Bold', 'textMuted')]), 20, 112);
  if (checked) return feedback(f, true, 'Đúng rồi!', '/ˈmʌðə(r)/ · mẹ', 'Từ tiếp', S['02'].id);
  put(f, box('HORIZONTAL', { name: 'Nút chữ', w: 350, h: 48, main: 'CENTER', cross: 'CENTER' }, [await T('Xem đáp án', 14, 'SemiBold', 'primaryGreen')]), 20, 721);
  go(put(f, await btn('Kiểm tra'), 20, 769), S['06a'].id);
};
await dictation(S['06'], 2 / 15, 'mot', false); await dictation(S['06a'], 3 / 15, 'mother', true);

// ---------- LEARN-01 số bài, số từ; tên trình độ và biểu tượng ABC ở cả tab Ngữ pháp
for (const [id, ch] of [['25:1436', '28 bài · 435 từ · đã xong 2 bài'], ['25:1472', 'A1 · 6 bài · 92 từ'], ['25:1476', '1/6'], ['25:1485', 'A2 · 3 bài · 48 từ'], ['25:1489', '1/3'], ['25:1498', 'B1 · 7 bài · 109 từ'], ['25:1502', '0/7'], ['25:1511', 'B2 · 12 bài · 186 từ'], ['25:1515', '0/12']]) await setText(id, ch);
for (const [id, pct] of [['25:1474', 1 / 6], ['25:1487', 1 / 3]]) { const b = await get(id); b.children[0].resize(b.width * pct, b.children[0].height); }
for (const id of ['25:1409', '25:1559']) for (const t of (await get(id)).findAllWithCriteria({ types: ['TEXT'] })) if (/^(Sơ cấp|Tiền trung cấp|Trung cấp|Cao cấp|Thành thạo)$/.test(t.characters)) await setText(t.id, 'Trình độ ' + t.characters.toLowerCase());
for (const id of ['25:1468', '25:1618']) { const n = await get(id); n.swapComponent(await get('42:51')); tint(n, 'level/A1-fg'); }

// ---------- ACC-01b lịch sử bài ôn tập
const row = async (title, sub, done, total) => {
  const ok = done >= total;
  const tail = total > 1 ? box('VERTICAL', { name: 'Tiến độ', w: 56, gap: 4, cross: 'MAX' }, [await T(`${done}/${total}`, 13, 'Bold', 'textMuted'), F(bar(done / total, 6, 'white', 'primaryGreen'))]) : await icon('21:75', 24, 'textMuted');
  const r = box('HORIZONTAL', { name: 'Dòng · ' + title, w: 338, p: [8, 10, 8, 10], gap: 12, cross: 'CENTER' }, [
    box('HORIZONTAL', { name: 'Ô biểu tượng', w: 40, h: 40, r: 12, fill: ok ? 'primaryGreen' : 'white', main: 'CENTER', cross: 'CENTER' }, [await icon(ok ? '21:84' : '21:159', 22, ok ? 'white' : 'primaryGreen')]),
    F(box('VERTICAL', { name: 'Chữ' }, [await T(title, 16, 'Bold', 'darkGreen'), await T(`${ok ? 'Đã học' : 'Đang học'} · ${sub}`, 13, 'Regular', 'textMuted')])), tail]);
  r.minHeight = 56; return r;
};
for (const [head, title, col, rows] of [
  ['25:2354', 'Đang học dở (3)', '25:2355', [['Gia đình', 'Từ vựng · A1', 0, 2], ['Du lịch', 'Từ vựng · A2', 0, 2], ['Thì quá khứ đơn', 'Ngữ pháp · A2', 0, 1]]],
  ['25:2370', 'Đã học (3)', '25:2371', [['Chào hỏi', 'Từ vựng · A1', 2, 2], ['Ăn uống', 'Từ vựng · A2', 2, 2], ['Mạo từ a/an/the', 'Ngữ pháp · A1', 1, 1]]],
]) {
  await setText(head, title);
  const c = await get(col); for (const k of [...c.children]) k.remove();
  for (const r of rows) { const n = await row(...r); c.appendChild(n); if (r[0] === 'Gia đình') go(n, S['03'].id); }
}

// ---------- ghi chú luồng và vài chỗ lệch sau khi đổi phông
const note = await get('25:2085');
note.fontName = { family: 'Nunito', style: 'Regular' };
note.characters = 'Luồng: tab Củng cố có 3 tab con: LEARN-01 Từ vựng (A1–B2), LEARN-01a Ngữ pháp (A1–C2, đánh dấu chủ điểm hay sai), LEARN-01b Phát âm IPA (tham khảo, không chấm). Bấm trình độ → lộ trình LEARN-02 → bấm bài mở bảng LEARN-03 → học thẻ LEARN-04 (chạm thẻ lật sang 04a, bấm mic 04b, xem hết 04c) → luyện tập LEARN-05 (đúng từ 80% thì xong bài 05b, chưa đủ 05c) → nghe viết LEARN-06, không bắt buộc. Luyện tập chỉ mở khi đã xem hết thẻ.';
[...note.characters].forEach((c, k) => { if (c === '→') note.setRangeFontName(k, k + 1, { family: 'Noto Sans', style: 'Regular' }); });
const guide = await get('21:344');
if (/Roboto/.test(guide.characters)) await setText('21:344', guide.characters.replace(/Roboto/g, 'Nunito'));
const rowComp = await get('21:225'); if (rowComp.layoutMode !== 'NONE') { rowComp.minHeight = 56; rowComp.layoutSizingVertical = 'HUG'; }
for (const s of pg.children) for (const f of s.children) if (/^(PRAC-04|ACC-05) /.test(f.name)) { const b = f.children.find(c => c.name === 'Bottom sheet'); if (b) b.y = f.height - b.height; }
const prac = await get('24:1693'); const low = Math.max(...prac.children.map(c => c.y + c.height)); if (low > prac.height - 40) prac.resizeWithoutConstraints(prac.width, low + 60);

// ---------- thanh tiến độ theo bề rộng thật, rồi nối liên kết
for (const [f, r, pct, h] of bars) r.resize(Math.max(h, f.width * pct), h);
for (const r of s3.findAll(n => n.name === 'Đã làm')) r.resize(r.parent.width / 6, 10);
const failed = [];
for (const [n, id] of links) {
  try { await n.setReactionsAsync([{ trigger: { type: 'ON_CLICK' }, actions: [{ type: 'NODE', destinationId: id, navigation: 'NAVIGATE', transition: { type: 'DISSOLVE', easing: { type: 'EASE_OUT' }, duration: .2 }, preserveScrollPosition: false }] }]); }
  catch (e) { failed.push(`${n.name} (${n.id}) → ${id}`); }
}
// ---------- qua use_figma thì chụp luôn trong cùng lượt gọi; plugin thường không có screenshot() nên bỏ qua
let acc = await get('25:2355'); while (acc.parent.type !== 'SECTION') acc = acc.parent; // khung ACC-01b
try {
  for (const f of [await get('25:1409'), ...Object.values(S), acc]) await f.screenshot({ scale: .75 });
} catch (e) { /* phần đã vẽ không bị ảnh hưởng */ }
return { frames: Object.values(S).map(f => f.name), links: links.length - failed.length, failed, check: ['25:1409', ...Object.values(S).map(f => f.id), acc.id] };
}

// ---------- phần chạy như plugin trong Figma desktop (use_figma không cần phần này)
(async () => {
  const pages = await Promise.all(['13:168', '13:169'].map(id => figma.getNodeByIdAsync(id)));
  if (!pages.every(p => p && p.type === 'PAGE')) return figma.closePlugin('Chưa vẽ gì: hãy mở file WeeSay rồi chạy lại plugin.');
  try {
    for (const p of pages) await p.loadAsync(); // component nằm ở trang 01, khung vẽ ở trang 03
    // Lưu một bản trong Version history để khôi phục nếu vẽ hỏng; chỉ lưu ở lần vẽ đầu. Không lưu được thì vẫn vẽ và báo rõ
    let luu = (await figma.getNodeByIdAsync('25:2084')).children.some(c => c.name.startsWith('LEARN-04b'));
    if (!luu) try { luu = !!await figma.saveVersionHistoryAsync('Trước khi vẽ khung từ vựng (PB-62)'); } catch (e) { console.error(e); }
    const r = await main();
    console.log(r);
    const check = await Promise.all(r.check.map(id => figma.getNodeByIdAsync(id)));
    for (const f of check) f.exportSettings = [{ format: 'PNG', constraint: { type: 'SCALE', value: 2 } }]; // Ctrl+Shift+E là xuất được ngay
    figma.currentPage.selection = check; figma.viewport.scrollAndZoomIntoView(check.slice(0, -1)); // chọn sẵn 14 khung để xuất ảnh kiểm tra
    figma.closePlugin(`Xong ${r.frames.length} khung, ${r.links} liên kết${r.failed.length ? `, ${r.failed.length} liên kết lỗi (xem console)` : ''}${luu ? '' : ' (không lưu được bản dự phòng)'}`);
  } catch (e) { console.error(e); figma.closePlugin('Lỗi: ' + e.message + '. Bấm Ctrl+Z để hoàn tác.'); }
})();
