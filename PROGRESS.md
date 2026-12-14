# Tiến độ hiện tại

Bản chụp ngắn của Google Sheet "Tiến độ đồ án tốt nghiệp" cho agent không đọc được Sheet. Lệch nhau thì theo Sheet:
https://docs.google.com/spreadsheets/d/1qoR48O5YfPbe9g1Nq3n3hfsmzd9y-R3H5yKsKuLvH9s/edit

**Đồng bộ lần cuối:** 11/12/2026 (Claude Code).

## Sprint hiện tại

- **Sprint 1** (01/12 – 14/12/2026), còn 3 ngày. Mục tiêu: khảo sát bên liên quan, sản phẩm tương tự, khảo sát người học; tìm hiểu công nghệ.
- Cam kết 16 điểm, đã xong 2 (PB-05). Toàn dự án: 7/216 điểm (3%), vận tốc trung bình 5 điểm/sprint.
- Sprint 0 đã đóng (5/7 điểm): prototype + cụm xác thực chạy trên Pixel 7, commit `96aa86a`. Còn PB-01 chờ GVHD.
- Sprint 2 (15/12 – 28/12/2026): phân tích yêu cầu (BPMN, yêu cầu, use case, user story, kiểm chứng bằng prototype), cam kết 20 điểm.

## Việc đang làm

Trạng thái theo Sheet. Cột "Agent" là phân công đề xuất (Sheet chưa có cột "Agent phụ trách"). Ghi chú gồm cả việc đã làm trong repo mà Sheet chưa ghi.

| Mã | Việc | Trạng thái (Sheet) | Agent | Ghi chú |
|---|---|---|---|---|
| PB-01 | Chốt các việc còn mở trong đề cương | Đang làm | Sinh viên | Đã gửi `Docs/Ha_Anh_Quan_15.docx` cho GVHD (10/12), chờ phản hồi |
| PB-05 | Phân tích các bên liên quan | Xong | Claude | URD mục 2.1 |
| PB-06 | So sánh ELSA, Duolingo Max | Đang làm | Claude | Đã viết mục 1.1.5 trong `Docs/Bao_cao_DATN.docx` (bảng 1.2); sinh viên đối chiếu lại nguồn [24]–[27] |
| PB-07 | Khảo sát người học bằng Google Form | Đang làm | Sinh viên | Bản nháp 21 câu `Docs/Khao_sat_nguoi_hoc_PB07.xlsx`, chờ duyệt rồi hỏi cô |
| PB-08 | Tìm hiểu LLM, prompting, structured output | Đang làm | Claude | Đã viết mục 1.1.2 trong `Docs/Bao_cao_DATN.docx` (23 tài liệu tham khảo), chờ duyệt |
| PB-09 | Thử Whisper qua Groq API với 1 file ghi âm | Đang làm | Claude | Script `experiments/pb09_whisper_groq/try_whisper.py` xong (14/12), có file thử giọng máy; chờ sinh viên tạo khóa Groq trong `.env` để chạy thật |
| PB-10 | Học FastAPI cơ bản | Đang làm | Sinh viên | Tài liệu `Docs/Tu_hoc_FastAPI_PB10.docx` (mục 10 có 5 bài tập, gửi Claude chấm) |
| PB-12 | Yêu cầu chức năng và phi chức năng | Đang làm (Sprint 2) | Claude | URD v1.5; SRS v0.4 (thêm FR-ADM-01..32, UC-A01..08, 11/12); Figma mockup + wireframe 12 màn web quản trị (commit `8d3b984`, `8fc52b4`). Còn sơ đồ use case, use case người học, ERD, API |
| PB-14 | Rà soát user story, bổ sung tiêu chí chấp nhận | Đang làm (Sprint 2) | Claude | User story + tiêu chí chấp nhận đã có trong URD; chờ rà đồng bộ cả Product Backlog |
| PB-61..PB-67 | Chuỗi ngày học, lộ trình ôn tập (từ vựng, ngữ pháp, IPA), lịch sử bài ôn, cài đặt, đăng xuất | Đang làm | Claude | Prototype xong (commit `0c738ac`), bố cục gọn (`a90fdf5`); backend làm ở sprint 6–8 |
| PB-68 | Soạn đủ nội dung lộ trình ôn tập | Backlog (Sprint 7) | Sinh viên | Soạn trên Google Sheet "Nội dung lộ trình ôn tập WeeSay" (link trong `AGENTS.md`); đã có bản mẫu |

## Vướng mắc / đề xuất

- Codex rời nhóm từ 11/12/2026 (hết gói): các việc test, review, script thử nghiệm ghi cho Codex dưới đây chuyển cho Claude Code. Sinh viên đổi cột "Agent phụ trách" trong Sheet (PB-09 và các việc khác đang ghi Codex).

- PB-01 chờ GVHD chốt bản đề cương cuối.
- Antigravity tạm dừng từ 10/12/2026 (hết gói). Việc giao diện tạm giao cho Claude Code.
- UR-27 (màn chào mừng) đã làm xong trong prototype (Claude). Phiên đăng nhập chỉ lưu trong bộ nhớ của `MockRepository`, nên tắt app là mất; lưu bền (JWT + secure storage) làm cùng backend.
- Giao diện xác thực đã Việt hóa toàn bộ (10/12/2026, sinh viên chốt). Chuỗi tiếng Việt trong `prototype/app/test/widget_test.dart` và `welcome_screen_test.dart` đã sửa theo (Claude, thêm `ensureVisible` cho test "Invalid email" vì nút bị đẩy khỏi khung 800×600). URD đã cập nhật theo (v1.3).
- Yêu cầu thay đổi 10/12/2026 (sinh viên chốt "làm đủ A1–C2"): bộ đếm chuỗi ở trang chủ, tab Lộ trình ôn tập (từ vựng A1–B2, ngữ pháp A1–C2, IPA), lịch sử 2 tab, hồ sơ có cài đặt và đăng xuất. Đã có trong prototype và backlog (`PB-61..PB-68`, sinh viên chốt không cần cô duyệt). URD v1.5 (UR-28..UR-34) và SRS v0.2 (FR-AUTH-12, FR-ACC-05..08, FR-STRK, FR-LRN, bảng `learning_items`, `learning_progress`) đã cập nhật. Khung Figma `LEARN-01..04`, `ACC-04`, `ACC-05` đã có ở trang `03 Mockup` (11/12/2026). Còn: soạn đủ nội dung lộ trình (`PB-68`). Luật chuỗi: một ngày có ít nhất một phiên luyện hoặc một bài ôn; hôm nay chưa học thì chuỗi chưa mất.

- Claude (nhận từ Codex 11/12): viết widget test cho các màn mới trong `prototype/app/lib/screens/` (đã chạy thử 2 luồng bằng test tạm rồi xóa). Hai luồng nên có: (1) khảo sát 5 bước → trang chủ người mới (HOME-01a) → lịch sử rỗng → đồng ý dữ liệu → xin quyền micro → 5 lượt luyện tập → góp ý → gợi ý kết thúc → tổng kết → trang chủ → xóa tài khoản; (2) chế độ mô phỏng + giả lập lỗi AI, mất mạng + kết thúc giữa chừng + "Xem lại từng lượt" + hộp thoại lên trình độ. Lưu ý: màn chào mừng có linh vật chạy animation liên tục nên không dùng `pumpAndSettle` ở đó; nạp trước dữ liệu mock bằng `tester.runAsync`.
- Claude (nhận từ Codex): viết widget test khả năng tiếp cận cho `conversation_screen.dart`: `find.bySemanticsLabel('Micro')` có hành động tap, gửi lượt qua `tester.semantics.tap`, bong bóng có nhãn `Câu của bạn, ổn|có góp ý` (Claude đã chạy bằng test tạm rồi xóa). Cần `tester.ensureSemantics()` và nạp mock bằng `runAsync`.

- Claude (nhận từ Codex): thêm widget test cho luồng "khảo sát lần đầu → màn đồng ý → trang chủ" và "làm lại khảo sát không hỏi đồng ý" (cần cuộn tới ô tích vì font test to hơn).

- Claude (nhận từ Codex): viết widget test cho web quản trị (`lib/main_admin.dart`, `lib/admin/`): đăng nhập (email sai định dạng báo lỗi, mật khẩu trống báo lỗi) → Tổng quan; Tình huống: thêm mới qua form (thiếu trường bắt buộc / ít hơn 2 mốc thì báo lỗi), ẩn, xóa có xác nhận; Người dùng: lọc trình độ + trạng thái, khóa/mở khóa; Phiên luyện: mở chi tiết, đánh dấu và bỏ đánh dấu góp ý sai; Cấu hình mô hình: đổi mô hình chính thì mô hình cũ vào đầu danh sách dự phòng, nút Lưu chỉ bật khi có thay đổi. Cần `tester.view.physicalSize` rộng ≥ 1280 để thấy menu đầy đủ; màn đăng nhập có linh vật chạy animation nên không dùng `pumpAndSettle` ở đó.
- Web quản trị: SRS v0.4 đã có mục 3.10 (FR-ADM-01..32) và use case UC-A01..08 (11/12). Còn: sơ đồ use case, mockup Figma (gói Starter có thể còn bị chặn lượt MCP). Prototype cần sửa cho khớp SRS khi làm backend: xóa mềm tình huống đã có phiên, nhật ký thao tác quản trị, xuất CSV thành tải tệp.

## Nhật ký agent

Mỗi phiên thêm một dòng ở cuối: ngày | agent | mã PB | đã làm | commit.

- 09/12/2026 | Claude Code | – | Tạo `AGENTS.md`, `PROGRESS.md`, rule cho Antigravity; chuyển nội dung `CLAUDE.md` sang `AGENTS.md` | commit "Thiết lập phối hợp agent"
- 10/12/2026 | Claude Code | PB-12 | URD v1.1: gắn style Heading cho đề mục; "chân dung người dùng" → persona; "hành trình" → "quy trình người dùng"; thêm luồng mở app (màn chào mừng / màn đăng nhập) và UR-27 | 2c14afb
- 10/12/2026 | Claude Code | PB-05, PB-06, PB-07, PB-08, PB-09, PB-10, UR-27 | `.gitignore` gốc; URD v1.2 (bên liên quan); `Bao_cao_DATN.docx` mục 1.1.2 và 1.1.5; bản nháp form khảo sát Excel; tài liệu tự học FastAPI; màn chào mừng UR-27 + 5 widget test (14/14 pass) | xem `git log`
- 10/12/2026 | Claude Code | PB-12 | Wireframe low-fi 13 màn app người học trên Figma (6 màn xác thực, 7 màn luồng luyện nói, mũi tên luồng, mã UR): https://www.figma.com/design/TSfKMIgJf5YuuRQGrnnFB5 . Ghi chú: 5 màn chính trong code còn rỗng nên vẽ theo spec; chữ cụm xác thực đang tiếng Anh, lệch yêu cầu "giao diện tiếng Việt" | commit này
- 10/12/2026 | Claude Code | PB-12 | Việt hóa chữ cụm xác thực trong code Flutter + test (14/14 pass, analyze sạch) và trên wireframe Figma | commit này
- 10/12/2026 | Claude Code | PB-12 | URD v1.3: sửa quy chuẩn ngôn ngữ (mục 3.3), trạng thái UR-01..04/UR-27 trong ma trận truy vết, bỏ lưu ý Việt hóa ở MVP; thêm dòng 1.2, 1.3 vào bảng kiểm soát, đổi số phiên bản ở đầu trang và bìa. Còn mở: ma trận ghi "Đã có UI prototype" cho UR-07..UR-19 trong khi 5 màn chính còn là khung rỗng | commit này
- 10/12/2026 | Claude Code | PB-12 | URD v1.4: tách nội dung không thuộc URD (con số kỹ thuật, công nghệ, tiến độ; bỏ cột trạng thái ở ma trận truy vết — mục "còn mở" ghi ở dòng trên đã hết). Tạo `Docs/SRS_WeeSay.docx` v0.1 (khung ISO 29148, FR/NFR đã chốt, đánh dấu "(chưa chốt)" các tham số mở). Thêm quy tắc tách URD/SRS/tiến độ vào AGENTS.md | commit này
- 10/12/2026 | Claude Code | PB-12 | Wireframe đợt 1: thêm 18 khung app người học trên Figma. Hàng C (9 màn): đồng ý xử lý dữ liệu, khảo sát bước 2–5, lịch sử, hồ sơ, xác nhận xóa tài khoản, gợi ý lên trình độ. Hàng D (9 trạng thái): lỗi AI, mất mạng, quyền micro, gợi ý kết thúc, kết thúc giữa chừng, trang chủ/lịch sử rỗng, mã xác minh lỗi, đang tải. Thêm component thanh điều hướng 3 tab và gắn vào trang chủ. Còn lại: wireframe web quản trị (đợt 2) | commit này
- 10/12/2026 | Claude Code | PB-12 | Sắp xếp lại file Figma: 3 trang (01 Thiết kế hệ thống, 02 Wireframe, 03 Mockup); 31 khung wireframe chia 5 section theo luồng, đổi tên theo mã màn (AUTH-01…, PRAC-03a…), mỗi section có dòng "Luồng" thay cho mũi tên cũ. Mockup hi-fi chưa dựng được: chạm giới hạn lượt gọi Figma MCP của gói Starter | commit này
- 10/12/2026 | Claude Code | – | Thiết kế logo WeeSay trong `prototype/app/assets/logo/`: đầu mèo trắng lấy theo linh vật có sẵn, cằm kéo thành đuôi bong bóng thoại; icon nền xanh `#269B59`, mark nền trong suốt, logo ngang (font Fredoka) bản nền sáng và nền tối; SVG + PNG. Chưa gắn vào app (launcher icon, `pubspec.yaml`) | commit này
- 10/12/2026 | Claude Code | – | Vẽ lại logo WeeSay theo `assets/references/WS Cat Mascot Login Concept Board.png` + mũ tốt nghiệp của linh vật trong app: mèo lông xù nháy mắt, khăn yếm "WS", mũ xanh; icon đổi sang nền mint (mũ xanh không chìm nền); logo ngang thêm khẩu hiệu "Learn English. Speak Better." theo ảnh tham chiếu. Chưa gắn vào app | commit này
- 10/12/2026 | Claude Code | – | Gắn logo WeeSay vào app: icon launcher Android (cả adaptive icon, nền `#EAF8ED`), iOS, web sinh bằng `flutter_launcher_icons` từ `assets/launcher/` (chạy lại: `dart run flutter_launcher_icons`; công cụ này sửa nhầm khóa `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` trong `project.pbxproj`, đã hoàn tác); tên hiển thị đổi thành "WeeSay" (Android, iOS, web); ô "WS" ở đầu màn xác thực thay bằng logo. Kiểm tra trên bản sạch từ HEAD: analyze sạch, 14/14 test. Cây làm việc hiện không biên dịch vì các màn đang làm dở của phiên khác (`main_shell.dart` thiếu `history_screen.dart`, `profile_screen.dart`; `ConversationScreen` chưa nhận `scenario`, `mode`), không thuộc commit này | commit này
- 10/12/2026 | Claude Code | PB-12 | Dựng màn app người học theo wireframe Figma (ONB-01..05, HOME-01/01a/01b/02, PRAC-01..06 và 03a..03e, ACC-01/01a/02/03); thêm `main_shell.dart` (3 tab), `labels.dart`, dữ liệu mock `email`, `consent_date`, `error_trend`; xem trên Flutter web (mobile 375×812). analyze sạch, 14/14 test; AUTH đã khớp wireframe sẵn nên không sửa | commit này
- 10/12/2026 | Claude Code | PB-12 | Yêu cầu thay đổi: chuỗi ngày học (trang chủ + bottom sheet lịch 7 ngày), tab Lộ trình ôn tập 3 tab với thẻ từ vựng lật, chủ điểm ngữ pháp nối hồ sơ lỗi, bảng 44 âm IPA; lịch sử thêm tab Bài ôn tập (đang học dở/đã học); hồ sơ thêm Cài đặt, Cách dùng, Đăng xuất. Analyze sạch, 14/14 test pass, đã xem trên web | xem `git log`
- 10/12/2026 | Claude Code | PB-61..PB-68 | Thêm 8 mục backlog mới vào Sheet (epic mới Lộ trình ôn tập, Tài khoản ở tab Tổng quan); ghi Nhật ký ngày 10/12 (sửa dòng ghi nhầm ngày 12/10/2026) | xem `git log`
- 10/12/2026 | Claude Code | PB-12, PB-61..PB-68 | URD v1.5: UR-28..UR-34, nhóm F (5.6), quy trình 6 (4.6), phạm vi V1, thuật ngữ, EXT-04/06, truy vết. SRS v0.2: FR-AUTH-12, FR-ACC-05..08, mục 3.11 FR-STRK, 3.12 FR-LRN, 2 bảng dữ liệu mới, 6.1, truy vết. Đã xuất PDF kiểm tra bố cục | xem `git log`
- 10/12/2026 | Claude Code | – | Trình bày lại tab Nhật ký trên Sheet: mỗi việc một dòng, ngày chỉ ở dòng đầu, kẻ ngăn giữa các ngày; đồng bộ PROGRESS.md với Sheet (điểm dự án, PB-12, PB-61..PB-68) | xem `git log`
- 10/12/2026 | Claude Code | – | Rà soát giao diện prototype bằng skill design-critique + accessibility-review (WCAG 2.1 AA), kết quả ở `Docs/Ra_soat_giao_dien_WeeSay.md`; chưa sửa code | xem `git log`
- 10/12/2026 | Claude Code | – | Sửa 3 lỗi nặng từ rà soát giao diện: màu primary `#1E7E47`, chấm ✓/! + vàng đậm, Semantics cho micro và bong bóng | xem `git log`
- 10/12/2026 | Claude Code | – | Thiết kế lại bố cục gọn (học cách sắp xếp từ ảnh mẫu, màu theo bảng tham khảo WS): widget chung, thanh điều hướng nổi, Hồ sơ, Trang chủ, Lộ trình, Lịch sử, Chi tiết tình huống, Tổng kết; thang chữ 6 bậc, tiêu đề hộp thoại đậm | xem `git log`
- 10/12/2026 | Claude Code | – | Lộ trình gom theo trình độ (viên thuốc `LevelPill`, bấm mở màn con), IPA gom theo nhóm; thẻ chính dùng linh vật động ló đầu, vẫy tay một lần khi vào tab (TickerMode), tắt nháy mắt định kỳ, tôn trọng "giảm chuyển động" | xem `git log`
- 10/12/2026 | Claude Code | – | Màn Cài đặt theo bố cục gọn: 5 khối nhóm (Luyện nói, Nhắc học, Học tập, Dữ liệu và quyền riêng tư, Tài khoản), xóa tài khoản tách khối riêng chữ đỏ | xem `git log`
- 10/12/2026 | Claude Code | – | Bố cục gọn cho các màn còn lại: Đồng ý dữ liệu (thẻ chính + khối nhóm, nút ghim đáy), Góp ý chi tiết (khối theo 4 tiêu chí, lỗi ngữ pháp hiện đủ lời giải thích), Bộ từ / chủ điểm ngữ pháp (thẻ chính + khối nhóm), thẻ lật nền mint, Khảo sát (5 vạch bước, lựa chọn trong khối), Hội thoại (viên mốc tiếp theo, khu micro nổi). Cụm xác thực giữ nguyên vì đã theo bảng tham khảo | xem `git log`
- 10/12/2026 | Claude Code | – | Màn đồng ý xử lý dữ liệu chuyển lên ngay sau khảo sát lần đầu, đồng ý rồi không hiện lại (làm lại khảo sát hay mở lại app đều không hỏi); chọn "Để sau" thì vẫn hỏi lại trước phiên luyện đầu vì chưa đồng ý không được gửi giọng nói (UR-05). Đã chạy thử bằng widget test tạm rồi xóa | xem `git log`
- 10/12/2026 | Claude Code | – | Đổi tên tab: Trang chủ → "Luyện nói" (biểu tượng micro), Lộ trình → "Củng cố" (bóng đèn), tiêu đề "Củng cố kiến thức"; khối tình huống ở tab Luyện nói thành viên thuốc (tối đa 3, nút "Tất cả" mở danh sách đủ); `LevelPill` chuyển sang `common_widgets.dart` | xem `git log`
- 10/12/2026 | Claude Code | PB-12 | Chốt ngày: SRS v0.3 (FR-ACC-01 hỏi đồng ý một lần sau khảo sát, FR-LRN-01 tab "Củng cố", 6.1 tên 4 tab); cập nhật AGENTS.md (cấu trúc repo, bố cục gọn), đồng bộ PROGRESS với Sheet (Sprint 1: 2/16 điểm, dự án 7/216); ghi Nhật ký Sheet; push GitHub | xem `git log`
- 11/12/2026 | Claude Code | PB-12 | Mockup hi-fi trên Figma khớp code hiện tại: trang `01 Thiết kế hệ thống` có biến màu `Màu WeeSay` (AppColors, heroMint, streakOrange, màu 6 trình độ), 9 kiểu chữ theo TextTheme (Roboto), 45 biểu tượng, linh vật WS, component nút/ô nhập/chip/StatPill/GroupTile/thanh tiêu đề/thanh điều hướng nổi 4 tab/chấm ✓ !; trang `03 Mockup` có 42 màn chia 7 section (AUTH 7, ONB 5, HOME 5, PRAC 6, PRAC trạng thái 6, LEARN 7, ACC 9), mã mới HOME-03, PRAC-03f, LEARN-01..04a, ACC-01b, ACC-02a, ACC-04, ACC-05. Chưa có: web quản trị | commit này
- 11/12/2026 | Claude Code | PB-12 | Gắn liên kết bấm thử trên trang `03 Mockup`: 165 liên kết (nút, dòng, viên tình huống, tab con, thanh điều hướng nổi 4 tab, nút quay lại); 2 điểm bắt đầu luồng: AUTH-01 (đã lưu phiên) và AUTH-02 (đăng nhập mới). Xem bằng nút Present trên Figma | commit này
- 11/12/2026 | Claude Code | PB-12 | Prototype web quản trị Flutter (UR-20..UR-26): `lib/main_admin.dart` + `lib/admin/`, đăng nhập linh vật, menu trái, 7 trang dữ liệu mock; analyze sạch, 14/14 test, đã xem trên web 1440 và 1024px | commit này
- 11/12/2026 | Claude Code | – | Bỏ Codex khỏi nhóm agent (hết gói): việc test, review, script thử nghiệm chuyển cho Claude Code | 33e7022
- 11/12/2026 | Claude Code | PB-12 | SRS v0.4: mục 3.10 web quản trị FR-ADM-01..32 (yêu cầu chung, tình huống, người dùng, thống kê, phiên luyện, theo dõi AI + CSV, cấu hình mô hình, prompt + đánh dấu góp ý sai); mục 4.3 đặc tả UC-A01..UC-A08; quy ước mã UC; 3 bảng dữ liệu mới; giao diện web quản trị (6.1); ma trận truy vết UR-20..26 → FR → UC. Đã xuất PDF bằng Word kiểm tra bố cục (30 trang) | commit này
- 11/12/2026 | Claude Code | PB-68 | Tạo Google Sheet mẫu "Nội dung lộ trình ôn tập WeeSay" (7 tab, ô chọn sẵn cấp độ/trạng thái/loại lỗi/mã cha, dữ liệu từ `learning_path.json`: 8 bộ, 17 bài, 68 từ, 18 chủ điểm, 36 ví dụ, 44 âm); ghi quyết định quản lý dữ liệu nội dung vào `AGENTS.md` | commit này
- 11/12/2026 | Claude Code | PB-12 | Mockup hi-fi web quản trị trên Figma, dựng theo code `lib/admin/` và bản chạy thử: 12 khung 1440×900 (ADM-01 đăng nhập, 02 Tổng quan, 03/03a Tình huống + form, 04/04a Người dùng + xóa, 05/05a Phiên luyện + chi tiết, 06/06a Theo dõi AI + CSV, 07 Cấu hình mô hình, 08 Prompt), 94 liên kết bấm thử; trang 01 thêm biến `admin/canvas`, `chart/purple`, `status/danger-bg`, 17 biểu tượng, component `admin/Mục menu` và `admin/Nhãn trạng thái` | commit này
- 11/12/2026 | Claude Code | PB-12 | Wireframe low-fi web quản trị trên Figma trang `02 Wireframe`: section `ADM · Web quản trị` 12 khung 1440×900 (ADM-01..08, 03a, 04a, 05a, 06a), cùng kiểu xám với wireframe app, nhãn mỗi màn ghi mã UR và FR-ADM theo SRS v0.4 cùng điều kiện vào màn, dòng luồng ở đầu section | commit này
- 14/12/2026 | Claude Code | PB-09 | Script `experiments/pb09_whisper_groq/try_whisper.py` gọi Whisper large-v3-turbo qua Groq (chỉ thư viện chuẩn, verbose_json + timestamps từng từ và đoạn, lưu JSON thô, đo độ trễ), `.env.example`; file thử `audio/tts_mau.wav` giọng máy có cài lỗi (không commit). Chưa chạy thật: chưa có khóa | commit này
