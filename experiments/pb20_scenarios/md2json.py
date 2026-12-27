"""PB-20: sinh JSON tình huống từ Docs/Tinh_huong_15.md (nguồn duy nhất).

Sửa nội dung tình huống trong file .md trước, rồi chạy lại:
    python experiments/pb20_scenarios/md2json.py Docs/Tinh_huong_15.md prototype/app/assets/mock/scenarios.json prototype/spec/scenarios.json backend/seed/scenarios.json
Bản ở backend/seed/ là dữ liệu nạp ban đầu cho bảng scenarios (PB-26). Trường ai_facts
chỉ dùng cho prompt nhập vai (app bỏ qua).
"""
import json, re, sys
md = open(sys.argv[1], encoding='utf-8').read()
TITLE_EN = {
 'restaurant_order':'Ordering at a restaurant','hotel_checkin':'Checking in at a hotel',
 'asking_directions':'Asking for directions','lost_luggage':'Reporting lost luggage',
 'hotel_complaint':'Complaining about a hotel room','parttime_interview':'Part-time job interview at a café',
 'job_interview':'Job interview','phone_screening':'Phone screening with a recruiter',
 'behavioral_interview':'Behavioral interview','salary_negotiation':'Discussing a job offer and salary',
 'weekend_smalltalk':'Weekend small talk with a colleague','phone_message':'Leaving a phone message',
 'schedule_meeting':'Scheduling a meeting','project_meeting':'Project team meeting',
 'customer_complaint':'Handling a customer complaint'}
out = []
for sec in re.split(r'\n### \d+\. ', md)[1:]:
    head, body = sec.split('\n', 1)
    m = re.match(r'`(\w+)` – (.+) \((\w+), (\w\d)\)', head)
    sid, title, goal, level = m.groups()
    f = dict(re.findall(r'- \*\*(.+?):\*\* (.+)', body))
    ai, user = [x.strip() for x in f['Vai AI / người học'].split('/')]
    ms = [x.strip() for x in re.split(r'\(\d\)', f['Mốc'])[1:]]
    ms = [x.rstrip(';').strip() for x in ms]
    table_err = re.search(r'\| `' + sid + r'` \|[^\n]*', md).group(0).split('|')[5]
    out.append({
      'id': sid, 'title_vi': title, 'title_en': TITLE_EN[sid], 'level': level, 'goal': goal,
      'description_vi': f['Bối cảnh'], 'ai_role': ai, 'user_role': user,
      'opening_line': f['Câu mở đầu'].strip('"'),
      'target_vocab': [v.strip() for v in f['Từ vựng mục tiêu'].split(',')],
      'milestones': [{'id': f'm{i}', 'description_vi': x[0].upper() + x[1:]} for i, x in enumerate(ms, 1)],
      'common_error_types': [e.strip() for e in table_err.split(',')],
      'ai_facts': f['Thông tin AI được dùng'],
    })
assert len(out) == 15 and len({s['id'] for s in out}) == 15
for s in out: assert 4 <= len(s['milestones']) <= 5 and len(s['target_vocab']) == 5 and len(s['common_error_types']) == 3, s['id']
for path in sys.argv[2:]:
    open(path, 'w', encoding='utf-8', newline='\n').write(json.dumps(out, ensure_ascii=False, indent=2) + '\n')
print('ok', [(s['id'], s['level'], s['goal'], len(s['milestones'])) for s in out])
