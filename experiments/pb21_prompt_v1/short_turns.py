"""PB-32: câu rút gọn tự nhiên của văn nói không bị bắt lỗi; câu nhiều lỗi thì tối đa 3 lỗi, lỗi sai nghĩa đứng trước.

    python short_turns.py     # gọi Gemini thật 12 lần, chỉ gửi câu tự viết dưới đây
"""
from concurrent.futures import ThreadPoolExecutor

from run import analyze, load_scenarios
from prompts import build_analysis_messages

SHORT = [  # (tình huống, câu AI hỏi, câu trả lời): câu nào cũng đúng trong văn nói
    ("restaurant_order", "How many people?", "Two, please."),
    ("restaurant_order", "Would you like still or sparkling water?", "Sparkling, thanks."),
    ("restaurant_order", "What can I get for you?", "The grilled fish, please."),
    ("restaurant_order", "Anything else?", "No, that's all."),
    ("hotel_checkin", "How long will you be staying?", "Three nights."),
    ("hotel_checkin", "Do you have a reservation?", "Yes, under Nguyen."),
    ("weekend_smalltalk", "Who did you go with?", "With my family."),
    ("weekend_smalltalk", "How was the weather?", "Not bad. A bit cold, though."),
    ("job_interview", "How many years of experience do you have?", "About three."),
    ("job_interview", "Are you ready to start?", "Um, yes, sure."),
]
MANY = [  # câu có hơn 3 lỗi
    ("weekend_smalltalk", "What did you do last weekend?",
     "Yesterday I go to beach with my friend and we eats many seafood and I am very exciting."),
    ("job_interview", "Why did you leave your last job?",
     "Because boss don't give me chance for learn new thing and salary were very little."),
]


def grade(case):
    scenarios = load_scenarios()
    scenario, ai_line, turn = case
    return analyze(build_analysis_messages(scenarios[scenario], ai_line, turn, scenarios), None)["result"]


with ThreadPoolExecutor(4) as pool:
    results = list(pool.map(grade, SHORT + MANY))

bad = 0
for (_, ai_line, turn), r in zip(SHORT + MANY, results):
    if r is None:
        print("KHÔNG CHẤM ĐƯỢC |", turn)
        bad += 1
        continue
    errors = [(e.span, e.correction, e.type, "sai nghĩa" if e.affects_meaning else "") for e in r.grammar.errors]
    wrong = bool(errors) or r.relevance.label != "relevant" if turn in [s[2] for s in SHORT] else len(errors) != 3
    bad += wrong
    print("SAI " if wrong else "đúng", "|", turn, "|", r.relevance.label, errors or "")
print(f"{len(results) - bad}/{len(results)} câu đúng như mong đợi")
