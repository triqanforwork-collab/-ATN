# Kế hoạch làm lại phần từ vựng của lộ trình ôn tập

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Mỗi trình độ từ vựng là một con đường gồm nhiều bài; mỗi bài học thẻ, luyện tập, nghe viết.

**Architecture:** Luật (mở khóa, đề luyện tập, so từ) là hàm thuần trong `lib/models/learning.dart`. Màn hình chỉ gọi luật và lưu qua `MockRepository`. Cảnh nền vẽ bằng `CustomPainter`, nút bài là widget thật để bấm và đọc màn hình được.

**Tech Stack:** Flutter 3.41.7, `flutter_tts`, `shared_preferences`, `speech_to_text` 7.4.0, phông Nunito.

**Spec:** `Docs/superpowers/specs/2026-12-25-lo-trinh-tu-vung-design.md`

**Cách chạy:** Claude Code tự làm cả kế hoạch trong một phiên (sinh viên yêu cầu "làm đi", 25/12/2026).

## Global Constraints

- Chữ giao diện tiếng Việt, chỉ viết hoa chữ đầu câu và tên riêng.
- Luyện tập đúng từ 80% mới mở bài sau; 10 câu, bài ít từ hơn thì số câu bằng số từ.
- Mic chỉ so từ máy nghe được, không chấm phát âm, không ảnh hưởng tiến độ, xin đồng ý ở lần bấm đầu.
- Không đổi tab Ngữ pháp và Phát âm IPA.
- Trước mỗi commit: `flutter analyze` không lỗi, `flutter test` đạt hết. Thông điệp bắt đầu bằng `PB-62:`.

## Review Focus

- Bấm "Tiếp" hoặc thoát khi mic đang nghe: hủy nghe, kết quả không gắn nhầm sang thẻ khác.
- Bấm nhanh hai lần vào đáp án hoặc nút "Kiểm tra": chỉ tính một lần.
- Thoát giữa luyện tập hoặc nghe viết: hỏi lại, không ghi điểm dở dang.
- Màn 320 px và chữ phóng to 1,3 lần: không tràn chữ, vẫn bấm được nút.
- Chèn thêm bài vào giữa trình độ sau này: bài đã học không bị khóa lại.

### Task 1: Phông, ảnh mèo, gói mic

**Files:** `assets/fonts/Nunito.ttf` + `OFL.txt`, `assets/mascot/cat_sit.png`, `cat_yay.png`, `pubspec.yaml`, `lib/core/theme/app_theme.dart`, `AndroidManifest.xml`, `ios/Runner/Info.plist`

- [x] Tải phông, xuất 2 ảnh mèo nền trong suốt, thêm gói, khai báo quyền micro
- [x] `fontFamily: 'Nunito'` trong theme; chạy lại toàn bộ test cũ

### Task 2: Nội dung và luật

**Files:** `assets/mock/learning_path.json`, `assets/mock/mock_user.json`, `lib/models/learning.dart`; test `test/vocab_rules_test.dart`

**Produces:**
- `VocabWord{word, ipa, pos, meaningVi, example, exampleVi, accept}`; `VocabLesson{id, level, titleVi, icon, words}`; `LearningPath.vocabLessons`
- `VocabProgress.of(Map<String, int> p, VocabLesson l)` có `cardsSeen, cardsDone, quizPassed, dictationDone, started`; khóa lưu `id`, `id:quiz`, `id:dictation` (hai khóa sau là phần trăm cao nhất)
- `bool isUnlocked(List<VocabLesson> lessons, int i, Map<String, int> p)`
- `List<QuizQuestion> buildQuiz(VocabLesson l, Random r)`; `QuizQuestion{prompt, options, answer, toEnglish}`
- `String lettersOf(String s)`; `bool heardMatches(VocabWord w, Iterable<String> heard)`

- [x] Test: khóa/mở ở 79% và 80%; chưa xem hết thẻ thì chưa mở luyện tập; bài đã học không bị khóa lại; đề đủ 4 đáp án khác nhau, không có hai đáp án cùng nghĩa; bài 8 từ ra 8 câu; "20" khớp "twenty"; "o'clock", "thank you" so đúng
- [x] Test nội dung: đủ trường, mã không trùng, A1 đúng 6 bài 92 từ và mỗi bài 15–20 từ, biểu tượng có trong bảng
- [x] Viết code và nội dung cho test đạt

### Task 3: Lưu tiến độ và mic

**Files:** `lib/data/mock_repository.dart`, `lib/data/speech.dart`; test `test/vocab_rules_test.dart`

**Produces:**
- `saveCardsSeen(String id, int seen)`, `saveStepScore(String id, String step, int percent)` (chỉ tăng, không giảm); `micConsent` đọc/ghi trên máy
- `Future<HearResult> listenOnce()`, `cancelListening()`; `HearResult{status, heard}`; `HearStatus{heard, silent, denied, offline, unavailable}`; `HearStatus hearStatusOf(String error)`

- [x] Test: điểm chỉ tăng; mở lại app vẫn còn; đổi mã lỗi của Android, iOS, web ra đúng trạng thái
- [x] Viết code

### Task 4: Màn lộ trình

**Files:** tạo `lib/screens/vocab_path_screen.dart`; sửa `learning_path_screen.dart`, `history_screen.dart`; test `test/vocab_flow_test.dart`

**Produces:** `VocabPathScreen({repository, level, openLessonId})`

- [x] Test: hiện "1/6 bài"; bấm bài khóa thì báo bài cần xong trước; bấm bài đang học thì hiện 3 bước, hai bước sau khóa
- [x] Vẽ cảnh, nút bài, thẻ nổi, bảng chọn bước, tự cuộn tới bài đang học

### Task 5: Các bước học

**Files:** tạo `lib/screens/vocab_step_screens.dart`; xóa `DeckScreen`, `VocabLessonScreen` trong `lesson_screens.dart`; test `test/vocab_flow_test.dart`

**Produces:** `VocabCardsScreen`, `VocabQuizScreen`, `VocabDictationScreen`, `StepResultScreen`

- [x] Test: học dở rồi vào lại đúng thẻ; xem hết thẻ mở hai bước; làm sai hết không mở bài sau, làm đúng thì mở; nghe viết "thank you"; từ chối mic vẫn học tiếp; 5 mục Review Focus
- [x] Viết code, xóa code cũ

### Task 6: Xem thật và tài liệu

- [x] `flutter build web`, xem từng màn ở 375×812 và 320×568, so với ảnh mẫu
- [x] Sửa URD (UR-29), SRS (FR-LRN-02, 03, 08, 10, thêm FR-LRN-11..13), `AGENTS.md`, `PROGRESS.md`; commit
