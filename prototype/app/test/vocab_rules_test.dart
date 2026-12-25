import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/data/speech.dart';
import 'package:speaking_practice_prototype/models/labels.dart';
import 'package:speaking_practice_prototype/models/learning.dart';

// PB-62: luật mở khóa, đề luyện tập, so từ của mic và nội dung từ vựng.
void main() {
  final path = LearningPath.fromJson(
    jsonDecode(File('assets/mock/learning_path.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final a1 = path.vocabLessons.where((l) => l.level == 'A1').toList();
  final n0 = a1[0].words.length;
  VocabWord word(String w) =>
      a1.expand((l) => l.words).firstWhere((x) => x.word == w);

  group('Mở khóa', () {
    test('Xem hết thẻ mới xong bước học thẻ', () {
      expect(VocabProgress.of({a1[0].id: n0 - 1}, a1[0]).cardsDone, isFalse);
      expect(VocabProgress.of({a1[0].id: n0}, a1[0]).cardsDone, isTrue);
      expect(VocabProgress.of({}, a1[0]).started, isFalse);
    });

    test('Luyện tập 79% chưa mở bài sau, 80% thì mở; bài đầu luôn mở', () {
      Map<String, int> p(int quiz) => {a1[0].id: n0, '${a1[0].id}:quiz': quiz};
      expect(isUnlocked(a1, 0, {}), isTrue);
      expect(isUnlocked(a1, 1, {}), isFalse);
      expect(isUnlocked(a1, 1, p(79)), isFalse);
      expect(isUnlocked(a1, 1, p(80)), isTrue);
      expect(isUnlocked(a1, 2, p(80)), isFalse);
    });

    test('Chèn thêm bài vào giữa thì bài đã học không bị khóa lại', () {
      final p = {a1[2].id: 3};
      expect(isUnlocked(a1, 2, p), isTrue);
    });
  });

  group('Đề luyện tập', () {
    test('Mỗi câu 4 đáp án khác nhau, chỉ một đáp án đúng, đủ hai chiều', () {
      for (final l in path.vocabLessons) {
        final quiz = buildQuiz(l, Random(1));
        expect(quiz.length, min(10, l.words.length), reason: l.id);
        expect(quiz.map((q) => q.toEnglish).toSet(), {true, false});
        expect(quiz.map((q) => q.word.word).toSet().length, quiz.length);
        for (final q in quiz) {
          expect(q.options.toSet().length, 4, reason: q.prompt);
          expect(q.options, contains(q.answer));
          final right = l.words.where(
            (w) => q.toEnglish
                ? w.meaningVi == q.prompt && q.options.contains(w.word)
                : w.word == q.prompt && q.options.contains(w.meaningVi),
          );
          expect(right.length, 1, reason: q.prompt);
        }
      }
    });
  });

  group('So từ', () {
    test('Nghe viết bỏ qua hoa thường, dấu cách và dấu nháy', () {
      expect(lettersOf("O'clock"), lettersOf('oclock'));
      expect(lettersOf('Thank You '), lettersOf('thankyou'));
      expect(lettersOf('mother'), isNot(lettersOf('other')));
    });

    test('Mic nhận chữ số và từ đồng âm, không nhận từ khác', () {
      expect(heardMatches(word('twenty'), ['20']), isTrue);
      expect(heardMatches(word('thousand'), ['1,000']), isTrue);
      expect(heardMatches(word('two'), ['Too']), isTrue);
      expect(heardMatches(word('mother'), ['other', 'Mother.']), isTrue);
      expect(heardMatches(word('mother'), ['other']), isFalse);
      expect(heardMatches(word('mother'), []), isFalse);
    });

    test('Mã lỗi của Android, iOS và web ra đúng tình huống', () {
      const cases = {
        'error_permission': HearStatus.denied,
        'not-allowed': HearStatus.denied,
        'error_network': HearStatus.offline,
        'error_network_timeout': HearStatus.offline,
        'network': HearStatus.offline,
        'error_no_match': HearStatus.silent,
        'error_speech_timeout': HearStatus.silent,
        'no-speech': HearStatus.silent,
        'error_language_unavailable': HearStatus.unavailable,
        'speech_not_supported': HearStatus.unavailable,
        'not supported': HearStatus.unavailable,
      };
      cases.forEach((code, s) => expect(hearStatusOf(code), s, reason: code));
    });
  });

  test('Nội dung: đủ trường, mã không trùng, đủ số bài và số từ', () {
    final lessons = path.vocabLessons;
    expect(lessons.map((l) => l.id).toSet().length, lessons.length);
    const want = {
      'A1': (6, 92),
      'A2': (3, 48),
      'B1': (7, 109),
      'B2': (12, 186),
    };
    for (final e in want.entries) {
      final ls = lessons.where((l) => l.level == e.key);
      expect((ls.length, ls.fold(0, (n, l) => n + l.words.length)), e.value);
    }
    for (final l in lessons) {
      expect(Labels.lessonIcons, contains(l.icon), reason: l.id);
      expect(l.words.length, inInclusiveRange(15, 20), reason: l.id);
      expect(l.words.map((w) => w.word).toSet().length, l.words.length);
      for (final w in l.words) {
        expect(Labels.partsOfSpeech, contains(w.pos), reason: w.word);
        expect(w.ipa, matches(r'^/.+/$'));
        for (final s in [w.meaningVi, w.example, w.exampleVi]) {
          expect(s.trim(), isNotEmpty, reason: w.word);
        }
        expect(
          w.example.toLowerCase(),
          contains(w.word.toLowerCase()),
          reason: 'câu ví dụ phải chứa từ để tô đậm',
        );
      }
    }
  });

  test('Tiến độ chỉ tăng và còn nguyên khi mở lại app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final repo = MockRepository();
    await repo.resetLearning();
    await repo.saveCardsSeen('x', 5);
    await repo.saveCardsSeen('x', 3);
    await repo.saveStepScore('x', 'quiz', 90);
    await repo.saveStepScore('x', 'quiz', 40);
    await repo.setMicConsent();
    final again = MockRepository();
    expect(await again.getLearningProgress(), {'x': 5, 'x:quiz': 90});
    expect(await again.getMicConsent(), isTrue);
    expect(await again.getPracticeDates(), isNotEmpty);
  });
}
