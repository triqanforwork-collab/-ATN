# 15 tình huống luyện nói WeeSay (PB-20)

Bản v1, chốt 14/12/2026. Sau khi có backend, bản này nạp vào bảng `scenarios`; từ đó sửa trên web quản trị (UR-20).

## Nguyên tắc chia

- 3 mục tiêu học, khớp khảo sát đầu vào: `travel` (du lịch), `interview` (phỏng vấn xin việc), `work` (công việc hằng ngày). Mỗi mục tiêu 5 tình huống.
- Trình độ trải đều: A2 = 5, B1 = 5, B2 = 5. Mỗi mục tiêu có đủ 3 trình độ, nên luật gợi ý luôn tìm được tình huống hợp cả trình độ lẫn mục tiêu.
- Mỗi tình huống gắn 3 loại lỗi hay gặp (`common_error_types`), dùng cho luật gợi ý "luyện đúng loại lỗi hay sai nhất". Trong mỗi mục tiêu, 7 loại lỗi có luật đều xuất hiện ít nhất một lần.
- 4–5 mốc mỗi tình huống: AI nhập vai dẫn dắt theo mốc, tổng kết báo mốc nào đã đạt.
- "Thông tin AI được dùng": những gì vai AI biết (giá, giờ, phòng trống...). AI chỉ dùng thông tin này, không bịa thêm. Người học hỏi ngoài phạm vi thì AI trả lời là không có thông tin.
- Các trường dùng tên khóa giống `prototype/app/assets/mock/scenarios.json`.

## Bảng tổng

| # | Mã | Tình huống | Mục tiêu | Trình độ | Loại lỗi hay gặp | Mã trong file nháp 300 câu |
|---|---|---|---|---|---|---|
| 1 | `restaurant_order` | Gọi món ở nhà hàng | travel | A2 | article, plural, preposition | `restaurant` |
| 2 | `hotel_checkin` | Nhận phòng khách sạn | travel | A2 | sva, preposition, article | `hotel` |
| 3 | `asking_directions` | Hỏi đường | travel | A2 | preposition, word_order, article | – |
| 4 | `lost_luggage` | Thất lạc hành lý ở sân bay | travel | B1 | tense, word_order, preposition | `luggage` |
| 5 | `hotel_complaint` | Phàn nàn về phòng khách sạn | travel | B2 | tense, word_form, sva | – |
| 6 | `parttime_interview` | Phỏng vấn việc làm thêm ở quán cà phê | interview | A2 | sva, plural, preposition | – |
| 7 | `job_interview` | Phỏng vấn xin việc | interview | B1 | tense, word_form, article | `interview` |
| 8 | `phone_screening` | Cuộc gọi sàng lọc với nhà tuyển dụng | interview | B1 | preposition, tense, word_order | – |
| 9 | `behavioral_interview` | Phỏng vấn: kể về một tình huống khó khăn | interview | B2 | tense, article, word_form | – |
| 10 | `salary_negotiation` | Trao đổi về lời mời làm việc và lương | interview | B2 | word_form, preposition, plural | – |
| 11 | `weekend_smalltalk` | Kể chuyện cuối tuần với đồng nghiệp | work | A2 | tense, plural, preposition | `weekend` |
| 12 | `phone_message` | Gọi điện và để lại lời nhắn | work | B1 | preposition, tense, sva | – |
| 13 | `schedule_meeting` | Sắp xếp lịch họp | work | B1 | preposition, tense, plural | – |
| 14 | `project_meeting` | Họp nhóm chia việc dự án | work | B2 | other, word_order, sva | `project` |
| 15 | `customer_complaint` | Xử lý khách hàng phàn nàn | work | B2 | tense, word_form, article | – |

Ghi chú về file nháp 300 câu:
- Đổi cột "Mã tình huống" theo cột cuối của bảng trên.
- Mã `interview` (phỏng vấn thực tập) gộp vào `job_interview`.
- Mã `project` trước là họp nhóm bạn cùng lớp, nay là họp nhóm dự án nói chung. Khi duyệt, xem lại cột "Câu AI hỏi" của các câu này.

## Chi tiết

### 1. `restaurant_order` – Gọi món ở nhà hàng (travel, A2)

- **Bối cảnh:** Bạn vào một nhà hàng ở London vào buổi tối. Hãy gọi đồ uống, món chính, hỏi về món ăn và yêu cầu thanh toán.
- **Vai AI / người học:** Waiter / Customer
- **Câu mở đầu:** "Good evening! Welcome to The Riverside. Do you have a reservation?"
- **Từ vựng mục tiêu:** reservation, menu, recommend, order, bill
- **Mốc:** (1) trả lời về việc đặt bàn; (2) gọi đồ uống; (3) hỏi về một món hoặc xin gợi ý; (4) gọi món chính; (5) yêu cầu thanh toán
- **Thông tin AI được dùng:** còn bàn trống; thực đơn: tomato soup £5, grilled chicken with rice £12, beef burger £11, vegetable pasta £10 (món chay), fish and chips £13; đồ uống: water, orange juice £3, coffee £2.5; món gợi ý: grilled chicken; nhận thẻ và tiền mặt.

### 2. `hotel_checkin` – Nhận phòng khách sạn (travel, A2)

- **Bối cảnh:** Bạn đến khách sạn sau một chuyến bay dài. Hãy làm thủ tục nhận phòng, hỏi về bữa sáng và wifi.
- **Vai AI / người học:** Receptionist / Guest
- **Câu mở đầu:** "Hello and welcome to Grand Plaza Hotel. How can I help you today?"
- **Từ vựng mục tiêu:** check in, booking, passport, breakfast, available
- **Mốc:** (1) nói tên và thông tin đặt phòng; (2) đưa giấy tờ tùy thân; (3) hỏi giờ ăn sáng; (4) hỏi về wifi hoặc tiện ích khác
- **Thông tin AI được dùng:** phòng đơn tầng 5, 3 đêm; bữa sáng 6:30–10:00 ở tầng 1, đã gồm trong giá; wifi miễn phí, mật khẩu ghi trên thẻ phòng; trả phòng trước 12:00; có hồ bơi tầng 8, mở 7:00–21:00.

### 3. `asking_directions` – Hỏi đường (travel, A2)

- **Bối cảnh:** Bạn đang ở trung tâm một thành phố lạ và cần đến ga tàu. Hãy hỏi đường một người đi đường, xác nhận lại hướng đi và hỏi mất bao lâu.
- **Vai AI / người học:** Local resident / Tourist
- **Câu mở đầu:** "Hi there, you look a bit lost. Can I help you?"
- **Từ vựng mục tiêu:** excuse me, how far, turn left, next to, opposite
- **Mốc:** (1) nói nơi muốn đến; (2) nhắc lại hướng đi để xác nhận; (3) hỏi khoảng cách hoặc thời gian; (4) hỏi cách đi khác (xe buýt, taxi); (5) cảm ơn
- **Thông tin AI được dùng:** ga tàu cách 800 m, đi bộ khoảng 10 phút: đi thẳng, rẽ trái ở ngân hàng, ga ở đối diện công viên, cạnh siêu thị; xe buýt số 12 từ bến bên kia đường, 5 phút một chuyến.

### 4. `lost_luggage` – Thất lạc hành lý ở sân bay (travel, B1)

- **Bối cảnh:** Bạn vừa hạ cánh nhưng vali không xuất hiện ở băng chuyền. Hãy báo mất hành lý, mô tả vali và để lại thông tin liên hệ.
- **Vai AI / người học:** Airline staff / Passenger
- **Câu mở đầu:** "Good afternoon. This is the baggage service desk. What seems to be the problem?"
- **Từ vựng mục tiêu:** luggage, flight number, describe, contact, compensation
- **Mốc:** (1) trình bày sự việc kèm số hiệu chuyến bay; (2) mô tả vali (màu, kích cỡ, đặc điểm); (3) cho biết đồ bên trong; (4) để lại số điện thoại và địa chỉ khách sạn; (5) hỏi bước tiếp theo hoặc bồi thường
- **Thông tin AI được dùng:** chuyến bay VN55 từ Hà Nội; hệ thống chưa thấy vali; thường tìm được trong 24–48 giờ và giao miễn phí đến khách sạn; được hoàn tối đa $50 mỗi ngày cho đồ dùng thiết yếu nếu giữ hóa đơn; mã hồ sơ LH2731.

### 5. `hotel_complaint` – Phàn nàn về phòng khách sạn (travel, B2)

- **Bối cảnh:** Điều hòa trong phòng hỏng từ tối qua và phòng ồn vì công trình bên cạnh. Hãy phàn nàn lịch sự và thương lượng một giải pháp hợp lý.
- **Vai AI / người học:** Front desk manager / Guest
- **Câu mở đầu:** "Good morning. I understand you'd like to speak to a manager. How can I help?"
- **Từ vựng mục tiêu:** complaint, unfortunately, inconvenience, upgrade, refund
- **Mốc:** (1) nêu vấn đề lịch sự; (2) nói vấn đề bắt đầu từ khi nào, ảnh hưởng ra sao; (3) từ chối hoặc đề nghị điều chỉnh phương án đầu tiên; (4) thống nhất giải pháp
- **Thông tin AI được dùng:** phương án đầu: cử thợ sửa trong 2 giờ; phương án sau: đổi sang phòng phía sau yên tĩnh hơn hoặc nâng hạng phòng miễn phí; nếu khách vẫn chưa hài lòng: giảm 20% một đêm; không hoàn tiền toàn bộ.

### 6. `parttime_interview` – Phỏng vấn việc làm thêm ở quán cà phê (interview, A2)

- **Bối cảnh:** Bạn là sinh viên, ứng tuyển vị trí phục vụ bán thời gian ở một quán cà phê. Hãy giới thiệu bản thân, nói thời gian có thể làm và lý do muốn làm.
- **Vai AI / người học:** Café manager / Applicant
- **Câu mở đầu:** "Hi, thanks for coming. So, tell me a little about yourself."
- **Từ vựng mục tiêu:** part-time, available, weekend, customer, friendly
- **Mốc:** (1) giới thiệu tên và ngành học; (2) nói các ngày và giờ có thể làm; (3) nói lý do muốn làm việc này; (4) hỏi về lương hoặc lịch làm
- **Thông tin AI được dùng:** cần người làm tối thứ Sáu và cả ngày cuối tuần; ca 4 tiếng; lương 30.000 đồng/giờ; có đào tạo pha chế tuần đầu; không cần kinh nghiệm.

### 7. `job_interview` – Phỏng vấn xin việc (interview, B1)

- **Bối cảnh:** Bạn phỏng vấn vị trí nhân viên văn phòng ở một công ty quốc tế. Hãy giới thiệu bản thân, kể về kinh nghiệm và đặt câu hỏi cho nhà tuyển dụng.
- **Vai AI / người học:** Interviewer / Candidate
- **Câu mở đầu:** "Thanks for coming in today. Could you start by telling me a little about yourself?"
- **Từ vựng mục tiêu:** experience, responsible for, strength, team, achieve
- **Mốc:** (1) giới thiệu bản thân; (2) kể kinh nghiệm làm việc hoặc thực tập; (3) nêu một điểm mạnh kèm ví dụ; (4) nói lý do ứng tuyển; (5) đặt câu hỏi cho nhà tuyển dụng
- **Thông tin AI được dùng:** vị trí Office Assistant, nhóm 6 người; làm 8:30–17:30, thứ Hai đến thứ Sáu; có thử việc 2 tháng; kết quả báo trong 1 tuần.

### 8. `phone_screening` – Cuộc gọi sàng lọc với nhà tuyển dụng (interview, B1)

- **Bối cảnh:** Bạn đã nộp hồ sơ online và nhận cuộc gọi từ bộ phận nhân sự. Hãy xác nhận vị trí, tóm tắt về bản thân và hẹn lịch phỏng vấn.
- **Vai AI / người học:** HR recruiter / Applicant
- **Câu mở đầu:** "Hello, this is Sarah from BrightTech. Is this a good time to talk about your application?"
- **Từ vựng mục tiêu:** position, apply, schedule, available, next step
- **Mốc:** (1) xác nhận đang nghe và vị trí đã ứng tuyển; (2) tóm tắt học vấn và kinh nghiệm; (3) chọn thời gian phỏng vấn; (4) hỏi hình thức và bước tiếp theo
- **Thông tin AI được dùng:** vị trí Junior Marketing Executive; phỏng vấn trực tiếp tại văn phòng tầng 12; khung giờ trống: thứ Ba 10:00, thứ Tư 14:00, thứ Năm 9:00; sẽ gửi email xác nhận; vòng 2 là bài kiểm tra viết.

### 9. `behavioral_interview` – Phỏng vấn: kể về một tình huống khó khăn (interview, B2)

- **Bối cảnh:** Nhà tuyển dụng hỏi về một lần bạn gặp khó khăn trong công việc hoặc học tập. Hãy kể theo trình tự: tình huống, việc bạn làm, kết quả, bài học.
- **Vai AI / người học:** Senior interviewer / Candidate
- **Câu mở đầu:** "Tell me about a time when you faced a difficult challenge at work or at university. How did you handle it?"
- **Từ vựng mục tiêu:** challenge, handle, deadline, solution, learn from
- **Mốc:** (1) mô tả tình huống; (2) nói việc mình đã làm; (3) nêu kết quả; (4) rút ra bài học; (5) trả lời câu hỏi đào sâu của AI
- **Thông tin AI được dùng:** không có thông tin cố định; AI hỏi đào sâu dựa trên câu chuyện của người học (ví dụ "What would you do differently?"), không tự kể thay.

### 10. `salary_negotiation` – Trao đổi về lời mời làm việc và lương (interview, B2)

- **Bối cảnh:** Bạn được mời nhận việc. Hãy cảm ơn, nêu mức lương mong muốn kèm lý do, hỏi về phúc lợi và đi đến thỏa thuận.
- **Vai AI / người học:** HR manager / Candidate
- **Câu mở đầu:** "Congratulations! We'd like to offer you the position. Do you have any questions about the offer?"
- **Từ vựng mục tiêu:** offer, salary, expectation, benefits, negotiate
- **Mốc:** (1) cảm ơn và thể hiện quan tâm; (2) nêu mức lương mong muốn kèm lý do; (3) hỏi về phúc lợi; (4) chấp nhận, đề xuất lại, hoặc xin thời gian suy nghĩ
- **Thông tin AI được dùng:** mức đề nghị 15 triệu đồng/tháng; có thể tăng tối đa lên 17 triệu nếu ứng viên nêu được lý do; phúc lợi: bảo hiểm sức khỏe, 12 ngày phép, thưởng tháng 13, làm từ xa thứ Sáu; cần trả lời trong 3 ngày.

### 11. `weekend_smalltalk` – Kể chuyện cuối tuần với đồng nghiệp (work, A2)

- **Bối cảnh:** Sáng thứ Hai, bạn gặp đồng nghiệp ở phòng pha trà. Hãy kể cuối tuần bạn đã làm gì và hỏi lại đồng nghiệp.
- **Vai AI / người học:** Colleague / Colleague
- **Câu mở đầu:** "Morning! How was your weekend? Did you do anything fun?"
- **Từ vựng mục tiêu:** went, visited, enjoyed, because, after that
- **Mốc:** (1) chào và trả lời cuối tuần thế nào; (2) kể ít nhất hai việc đã làm; (3) nói cảm nhận và lý do; (4) hỏi lại đồng nghiệp
- **Thông tin AI được dùng:** cuối tuần của AI: thứ Bảy đi xem phim với gia đình, Chủ nhật ở nhà nấu ăn; tuần này AI có buổi họp lớn thứ Tư.

### 12. `phone_message` – Gọi điện và để lại lời nhắn (work, B1)

- **Bối cảnh:** Bạn gọi đến công ty đối tác để gặp anh Mark về đơn hàng, nhưng anh ấy không có ở đó. Hãy để lại lời nhắn rõ ràng.
- **Vai AI / người học:** Receptionist / Caller
- **Câu mở đầu:** "Good morning, Green Office Supplies. How may I help you?"
- **Từ vựng mục tiêu:** speak to, message, call back, urgent, available
- **Mốc:** (1) giới thiệu tên, công ty và người cần gặp; (2) để lại lời nhắn kèm lý do; (3) cho số điện thoại và thời gian tiện gọi lại; (4) xác nhận lại lời nhắn
- **Thông tin AI được dùng:** Mark đang họp, khoảng 15:00 rảnh; lễ tân ghi lại tên, số điện thoại và lời nhắn rồi đọc lại; có thể chuyển máy sang trợ lý của Mark nếu khách nói việc gấp.

### 13. `schedule_meeting` – Sắp xếp lịch họp (work, B1)

- **Bối cảnh:** Bạn cần hẹn một buổi họp với trưởng nhóm để trao đổi về báo cáo tháng. Hãy nêu mục đích, đề xuất thời gian và xử lý khi lịch bị trùng.
- **Vai AI / người học:** Team leader / Team member
- **Câu mở đầu:** "Hi, do you have a minute? You said you wanted to talk about something?"
- **Từ vựng mục tiêu:** schedule, available, reschedule, agenda, confirm
- **Mốc:** (1) nêu mục đích buổi họp; (2) đề xuất thời gian; (3) đưa ra thời gian khác khi trùng lịch; (4) xác nhận thời gian, địa điểm, thời lượng
- **Thông tin AI được dùng:** trưởng nhóm bận cả ngày thứ Ba và sáng thứ Tư; rảnh chiều thứ Tư sau 14:00 và sáng thứ Năm; phòng họp B còn trống; họp tối đa 30 phút.

### 14. `project_meeting` – Họp nhóm chia việc dự án (work, B2)

- **Bối cảnh:** Nhóm bạn có 2 tuần để hoàn thành một bài thuyết trình. Hãy cùng đồng đội chia việc, phản đối lịch sự khi chưa đồng ý và đi đến thỏa hiệp.
- **Vai AI / người học:** Teammate / Teammate
- **Câu mở đầu:** "OK, so we have two weeks for the presentation. How do you think we should divide the work?"
- **Từ vựng mục tiêu:** suggest, deadline, divide, disagree, compromise
- **Mốc:** (1) đề xuất cách chia việc; (2) phản đối lịch sự một ý của AI, kèm lý do; (3) đưa ra phương án thỏa hiệp; (4) chốt việc của mỗi người và hạn nộp
- **Thông tin AI được dùng:** bài thuyết trình 4 phần: nghiên cứu, số liệu, slide, luyện nói; AI muốn làm slide và đề xuất người học làm cả nghiên cứu lẫn số liệu (để người học phản đối); AI bận cuối tuần đầu.

### 15. `customer_complaint` – Xử lý khách hàng phàn nàn (work, B2)

- **Bối cảnh:** Bạn là nhân viên chăm sóc khách hàng của một cửa hàng online. Một khách gọi đến phàn nàn vì nhận được hàng hỏng. Hãy xin lỗi, hỏi rõ vấn đề và đưa ra giải pháp.
- **Vai AI / người học:** Upset customer / Customer service staff
- **Câu mở đầu:** "Hello, I ordered a coffee machine from your website and it arrived broken. I'm really not happy about this."
- **Từ vựng mục tiêu:** apologize, understand, replace, refund, solution
- **Mốc:** (1) xin lỗi và thể hiện thông cảm; (2) hỏi mã đơn hàng và tình trạng hư hỏng; (3) đưa ra giải pháp (đổi hàng hoặc hoàn tiền); (4) xác nhận bước tiếp theo và thời gian
- **Thông tin AI được dùng:** mã đơn #48213, giao hôm qua; máy bị nứt vỏ, không bật được; khách muốn nhận máy mới trước thứ Bảy vì làm quà; nếu không kịp thì khách muốn hoàn tiền.
