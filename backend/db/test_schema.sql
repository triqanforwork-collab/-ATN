-- PB-18: kiểm tra schema.sql trên PostgreSQL 16 thật, bằng dữ liệu thật của repo.
-- Chạy ở thư mục gốc của repo (PowerShell), cả bài nằm trong một transaction rồi hủy nên chạy lại được:
--   docker run --rm -d --name weesay-schema-test -e POSTGRES_HOST_AUTH_METHOD=trust -v "${PWD}/backend:/backend:ro" -v "${PWD}/prototype/app/assets/mock:/mock:ro" postgres:16
--   docker exec weesay-schema-test psql -U postgres -q -v ON_ERROR_STOP=1 -f /backend/db/test_schema.sql
--   docker stop weesay-schema-test
BEGIN;
\ir schema.sql

-- Câu ghi sai phải bị từ chối, và bị từ chối đúng lý do (mã lỗi của PostgreSQL).
CREATE FUNCTION pg_temp.must_fail(query text, want text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    BEGIN
        EXECUTE query;
    EXCEPTION WHEN OTHERS THEN
        ASSERT SQLSTATE = want, format('%s bị từ chối vì %s (%s), đáng lẽ vì %s', query, SQLSTATE, SQLERRM, want);
        RETURN;
    END;
    RAISE EXCEPTION 'đáng lẽ phải bị từ chối: %', query;
END $$;

-- ===== 1. Nội dung thật nạp vừa lược đồ =====
INSERT INTO scenarios (id, title_vi, title_en, level, goal, description_vi, ai_role, user_role, opening_line,
                       target_vocab, milestones, common_error_types, ai_facts)
SELECT s->>'id', s->>'title_vi', s->>'title_en', (s->>'level')::cefr_level, (s->>'goal')::practice_goal,
       s->>'description_vi', s->>'ai_role', s->>'user_role', s->>'opening_line',
       ARRAY(SELECT jsonb_array_elements_text(s->'target_vocab')), s->'milestones',
       ARRAY(SELECT jsonb_array_elements_text(s->'common_error_types'))::error_type[], s->>'ai_facts'
FROM jsonb_array_elements(pg_read_file('/mock/scenarios.json')::jsonb) s;

CREATE TEMP TABLE path AS SELECT pg_read_file('/mock/learning_path.json')::jsonb AS doc;
INSERT INTO learning_items (id, kind, level, title_vi, icon, content, position)
SELECT l->>'id', 'vocab_lesson', (l->>'level')::cefr_level, l->>'title_vi', l->>'icon', l->'words', n
FROM path, jsonb_array_elements(doc->'vocab_lessons') WITH ORDINALITY x(l, n);
INSERT INTO learning_items (id, kind, level, title_vi, content, error_type, position)
SELECT t->>'id', 'grammar_topic', (g->>'level')::cefr_level, t->>'title_vi',
       jsonb_build_object('summary_vi', t->'summary_vi', 'examples', t->'examples'), (t->>'error_type')::error_type, n
FROM path, jsonb_array_elements(doc->'grammar_levels') g, jsonb_array_elements(g->'topics') WITH ORDINALITY x(t, n);
INSERT INTO learning_items (id, kind, title_vi, content, position)
SELECT 'ipa_' || row_number() OVER (ORDER BY gn, n), 'ipa_sound', s->>'symbol', s || jsonb_build_object('group_vi', g->'name_vi'), n
FROM path, jsonb_array_elements(doc->'ipa_groups') WITH ORDINALITY y(g, gn), jsonb_array_elements(g->'sounds') WITH ORDINALITY x(s, n);

DO $$ BEGIN
    ASSERT (SELECT count(*) FROM scenarios) = 15;
    ASSERT (SELECT array_agg(c ORDER BY kind) FROM (SELECT kind, count(*) c FROM learning_items GROUP BY kind) t) = (SELECT ARRAY[jsonb_array_length(doc->'vocab_lessons'),
            (SELECT sum(jsonb_array_length(g->'topics')) FROM jsonb_array_elements(doc->'grammar_levels') g),
            (SELECT sum(jsonb_array_length(g->'sounds')) FROM jsonb_array_elements(doc->'ipa_groups') g)]::bigint[] FROM path),
        'nạp đủ số bài từ vựng, chủ điểm ngữ pháp, âm IPA có trong tệp nội dung';
END $$;

-- ===== 2. Hai người học, một quản trị viên; người 1 có một phiên gồm 5 lượt lấy từ 5 mẫu JSON hợp lệ =====
INSERT INTO users (role, full_name, email, phone, google_sub, password_hash, age_confirmed_at) VALUES
    ('learner', 'Người học một', 'mot@example.com', NULL, NULL, 'x', now()),
    ('learner', 'Người học hai', NULL, '+84901234567', NULL, 'x', now()),
    ('admin', 'Quản trị viên', 'admin@example.com', NULL, NULL, 'x', now());
INSERT INTO prompt_versions (kind, version, content, is_active) VALUES
    ('roleplay', 1, 'r1', true), ('analysis', 1, 'a1', true), ('analysis', 2, 'a2', false);
INSERT INTO sessions (user_id, scenario_id, scenario_snapshot, mode, roleplay_prompt_id, analysis_prompt_id)
SELECT u, s.id, to_jsonb(s), 'practice', 1, 2 FROM scenarios s, unnest('{1,2}'::int[]) u WHERE s.id = 'weekend_smalltalk';

CREATE TEMP TABLE sample AS
SELECT n, s->>'turn' AS turn, s->'output' AS o
FROM jsonb_array_elements(pg_read_file('/backend/tests/analysis_samples.json')::jsonb->'valid') WITH ORDINALITY x(s, n);
INSERT INTO turns (session_id, turn_no, audio_path, transcript, words, words_per_minute, ai_reply)
SELECT 1, n, format('audio/1/%s.m4a', n), turn, '[]', 100, 'Great!' FROM sample ORDER BY n;
INSERT INTO turns (session_id, turn_no, audio_path, transcript, words) VALUES (2, 1, 'audio/2/6.m4a', 'I like music.', '[]');
INSERT INTO feedback (turn_id, praise_vi, corrected, relevance, relevance_reason_vi, milestones_reached, raw)
SELECT n, o->>'praise_vi', o#>>'{grammar,corrected}', (o#>>'{relevance,label}')::relevance_label, o#>>'{relevance,reason_vi}',
       ARRAY(SELECT jsonb_array_elements_text(o->'milestones_reached')), o FROM sample;
INSERT INTO errors
SELECT n, i, (e->>'type')::error_type, e->>'span', e->>'correction', e->>'explanation_vi',
       (e->>'affects_meaning')::boolean, (e->>'needs_context')::boolean
FROM sample, jsonb_array_elements(o#>'{grammar,errors}') WITH ORDINALITY x(e, i);
INSERT INTO vocab_usage SELECT n, w FROM sample, jsonb_array_elements_text(o#>'{vocab,used}') w;
INSERT INTO recommendations (user_id, scenario_id, reason_vi) VALUES (1, 'hotel_checkin', 'Hợp trình độ của bạn.');
-- Lượt n mất n giây mỗi lời gọi; lượt 1 bị JSON lỗi ở mô hình chính rồi được mô hình dự phòng chấm.
INSERT INTO llm_calls (turn_id, kind, model, attempt, status, prompt_version_id, latency_ms, tokens_in, tokens_out, cost_usd)
SELECT n, k, 'gemini-3.5-flash-lite', 1, CASE WHEN n = 1 AND k = 'analysis' THEN 'invalid_json' ELSE 'ok' END::llm_call_status,
       1, n * 1000, 900, 200, 0.000340
FROM sample, unnest('{roleplay,analysis}'::llm_call_kind[]) k
UNION ALL SELECT 1, 'analysis', 'gpt-6-luna', 1, 'ok', 2, 1500, 900, 200, 0.000500;

DO $$ BEGIN
    ASSERT (SELECT count(*) FROM errors) = 4, 'một lỗi ở mẫu 2, ba lỗi ở mẫu 3';
    -- FR-ADM-19: mô hình đã phân tích một lượt là lời gọi phân tích thành công của lượt đó.
    ASSERT (SELECT model FROM llm_calls WHERE turn_id = 1 AND kind = 'analysis' AND status = 'ok') = 'gpt-6-luna';
    -- FR-ADM-21: p50 của Gemini với độ trễ 1, 1, 2, 2, 3, 3, 4, 4, 5, 5 giây là 3 giây.
    ASSERT (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY latency_ms) FROM llm_calls WHERE model LIKE 'gemini%') = 3000;
END $$;

-- ===== 3. Sửa tình huống giữa phiên: phiên giữ nội dung lúc bắt đầu (FR-ADM-06) =====
UPDATE scenarios SET title_vi = 'Tên mới', target_vocab = '{new}' WHERE id = 'weekend_smalltalk';
DO $$ BEGIN
    ASSERT (SELECT scenario_snapshot->>'title_vi' <> 'Tên mới' AND scenario_snapshot->'target_vocab' ? 'went' FROM sessions WHERE id = 1);
END $$;
SELECT pg_temp.must_fail($q$DELETE FROM scenarios WHERE id = 'weekend_smalltalk'$q$, '23503') \g /dev/null

-- ===== 4. Chuỗi ngày học (FR-STRK-02): cùng một bài, mỗi ngày một bước =====
INSERT INTO learning_progress (user_id, item_id, cards_seen) VALUES (1, 'v_a1_greet', 15);
INSERT INTO study_days (user_id) VALUES (1);
UPDATE learning_progress SET practice_best = 90, updated_at = now() + interval '1 day' WHERE user_id = 1;
INSERT INTO study_days SELECT 1, study_date - d FROM study_days, unnest('{1,3,4,5,6}'::int[]) d;
INSERT INTO study_days SELECT user_id, study_date FROM study_days ON CONFLICT DO NOTHING; -- học tiếp trong ngày thì không đổi
CREATE FUNCTION pg_temp.streak(uid bigint, today date, OUT current_len bigint, OUT longest bigint) LANGUAGE sql AS $$
    WITH runs AS (
        SELECT count(*) AS len, max(study_date) AS last_day
        FROM (SELECT study_date, study_date - row_number() OVER (ORDER BY study_date)::int AS grp FROM study_days WHERE user_id = uid) d
        GROUP BY grp)
    SELECT coalesce(max(len) FILTER (WHERE last_day >= today - 1), 0), coalesce(max(len), 0) FROM runs
$$;
DO $$ DECLARE today date := (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date; BEGIN
    ASSERT (SELECT (current_len, longest) = (2, 4) FROM pg_temp.streak(1, today)), 'hôm qua và hôm nay; dài nhất là 4 ngày trước đó';
    ASSERT (SELECT current_len = 2 FROM pg_temp.streak(1, today + 1)), 'hôm sau chưa học thì chuỗi chưa mất';
    ASSERT (SELECT current_len = 0 FROM pg_temp.streak(1, today + 2)), 'bỏ trọn một ngày thì mất chuỗi';
    ASSERT (SELECT (current_len, longest) = (0, 0) FROM pg_temp.streak(2, today));
END $$;

-- ===== 5. Dữ liệu sai bị chặn ở CSDL =====
SELECT pg_temp.must_fail(q, want) FROM (VALUES
    ($q$INSERT INTO errors VALUES (6, 1, 'tense', 'a', 'b', 'c', false, false)$q$, '23503'), -- lượt 6 chưa có feedback
    ($q$INSERT INTO errors VALUES (3, 4, 'tense', 'a', 'b', 'c', false, false)$q$, '23514'), -- lỗi thứ tư
    ($q$INSERT INTO errors VALUES (1, 1, 'spelling', 'a', 'b', 'c', false, false)$q$, '22P02'), -- loại lỗi lạ
    ($q$INSERT INTO turns (session_id, turn_no, audio_path, transcript, words) VALUES (1, 1, 'a', 'b', '[]')$q$, '23505'), -- gửi trùng lượt
    ($q$INSERT INTO users (full_name, password_hash, age_confirmed_at) VALUES ('Không định danh', 'x', now())$q$, '23514'),
    ($q$INSERT INTO users (full_name, email, age_confirmed_at) VALUES ('Không mật khẩu', 'a@example.com', now())$q$, '23514'),
    ($q$INSERT INTO users (full_name, email, password_hash, age_confirmed_at) VALUES ('Chữ hoa', 'A@example.com', 'x', now())$q$, '23514'),
    ($q$INSERT INTO users (full_name, email, password_hash, age_confirmed_at) VALUES ('Trùng', 'mot@example.com', 'x', now())$q$, '23505'),
    ($q$INSERT INTO users (full_name, phone, password_hash, age_confirmed_at) VALUES ('Sai số', '0901234567', 'x', now())$q$, '23514'),
    ($q$INSERT INTO users (full_name, email, password_hash) VALUES ('Chưa xác nhận tuổi', 'b@example.com', 'x')$q$, '23502'),
    ($q$UPDATE users SET survey_done_at = now() WHERE id = 1$q$, '23514'), -- khảo sát xong mà thiếu trình độ
    ($q$UPDATE users SET level = 'C1' WHERE id = 1$q$, '23514'),
    ($q$UPDATE sessions SET ended_at = now() WHERE id = 1$q$, '23514'), -- kết thúc mà không có tổng kết
    ($q$UPDATE sessions SET score_vocab = 101 WHERE id = 1$q$, '23514'),
    ($q$UPDATE prompt_versions SET is_active = true WHERE kind = 'analysis'$q$, '23505'), -- hai bản cùng đang dùng
    ($q$UPDATE scenarios SET milestones = '[{"id": "m1"}]'$q$, '23514'),
    ($q$UPDATE scenarios SET target_vocab = '{}'$q$, '23514'),
    ($q$UPDATE feedback SET flag_note = 'bắt lỗi câu đúng' WHERE turn_id = 1$q$, '23514'), -- ghi chú mà không đánh dấu
    ($q$UPDATE learning_items SET level = 'A1' WHERE kind = 'ipa_sound'$q$, '23514'),
    ($q$UPDATE learning_progress SET practice_best = 120$q$, '23514')
) t(q, want) \g /dev/null

-- ===== 6. Đánh dấu góp ý sai, rồi xóa quản trị viên: dấu còn, tên người đánh dấu trống =====
UPDATE feedback SET flag_note = 'bắt lỗi câu đúng', flagged_by = 3, flagged_at = now() WHERE turn_id = 2;
INSERT INTO admin_audit_log (admin_id, action, target_type, target_id) VALUES (3, 'feedback.flag', 'feedback', '2');
DELETE FROM users WHERE id = 3;
DO $$ BEGIN
    ASSERT (SELECT flagged_by IS NULL AND flagged_at IS NOT NULL AND flag_note <> '' FROM feedback WHERE turn_id = 2);
    ASSERT (SELECT admin_id IS NULL FROM admin_audit_log);
END $$;

-- ===== 7. Xóa tài khoản người 1: không còn dữ liệu của người đó, người 2 còn nguyên, số liệu chi phí còn đủ =====
CREATE TEMP TABLE cost_before AS SELECT count(*) AS n, sum(cost_usd) AS usd FROM llm_calls;
DELETE FROM users WHERE id = 1;
DO $$ BEGIN
    ASSERT (SELECT array_agg(user_id) FROM sessions) = '{2}';
    ASSERT (SELECT array_agg(session_id) FROM turns) = '{2}';
    ASSERT NOT EXISTS (SELECT FROM feedback) AND NOT EXISTS (SELECT FROM errors) AND NOT EXISTS (SELECT FROM vocab_usage);
    ASSERT NOT EXISTS (SELECT FROM recommendations) AND NOT EXISTS (SELECT FROM learning_progress) AND NOT EXISTS (SELECT FROM study_days);
    ASSERT (SELECT (count(*), sum(cost_usd)) = (SELECT n, usd FROM cost_before) FROM llm_calls);
    ASSERT NOT EXISTS (SELECT FROM llm_calls WHERE turn_id IS NOT NULL);
END $$;

\echo test_schema OK
ROLLBACK;
