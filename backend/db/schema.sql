-- PB-18: lược đồ CSDL của WeeSay, PostgreSQL 16.
-- Đây là nguồn duy nhất của thiết kế CSDL. Docs/so_do/ve_thiet_ke.py đọc file này để vẽ ERD
-- và sinh từ điển dữ liệu, nên mỗi cột viết trên một dòng, mô tả đặt sau dấu --.
-- Kiểm tra: xem cách chạy ở đầu file test_schema.sql.

CREATE TYPE account_role    AS ENUM ('learner', 'admin');
CREATE TYPE cefr_level      AS ENUM ('A1', 'A2', 'B1', 'B2', 'C1', 'C2');
CREATE TYPE practice_goal   AS ENUM ('travel', 'interview', 'work');
CREATE TYPE practice_mode   AS ENUM ('practice', 'simulation');
CREATE TYPE scenario_status AS ENUM ('visible', 'hidden', 'deleted');
-- Hai kiểu dưới đây phải trùng danh sách trong backend/app/analysis.py (test_analysis.py kiểm tra).
CREATE TYPE error_type      AS ENUM ('tense', 'article', 'sva', 'preposition', 'word_order', 'word_form', 'plural', 'other');
CREATE TYPE relevance_label AS ENUM ('relevant', 'partially_relevant', 'off_topic');
CREATE TYPE llm_call_kind   AS ENUM ('roleplay', 'analysis');
CREATE TYPE llm_call_status AS ENUM ('ok', 'timeout', 'invalid_json', 'error');
CREATE TYPE learning_kind   AS ENUM ('vocab_lesson', 'grammar_topic', 'ipa_sound');

-- ===== Tài khoản =====

-- Tài khoản người học và quản trị viên, kèm kết quả khảo sát đầu vào và cài đặt cá nhân.
CREATE TABLE users (
    id                 bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã tài khoản
    role               account_role NOT NULL DEFAULT 'learner', -- vai trò: người học hoặc quản trị viên
    full_name          text         NOT NULL CHECK (length(trim(full_name)) >= 2), -- họ tên
    email              text         UNIQUE CHECK (email = lower(email)), -- email, lưu chữ thường; trống nếu đăng ký bằng số điện thoại
    phone              text         UNIQUE CHECK (phone ~ '^\+84[0-9]{9,11}$'), -- số điện thoại, mã vùng +84
    google_sub         text         UNIQUE, -- mã tài khoản Google, có khi đăng nhập bằng Google
    password_hash      text, -- mật khẩu đã băm; trống nếu chỉ đăng nhập bằng Google
    is_locked          boolean      NOT NULL DEFAULT false, -- quản trị viên đã khóa tài khoản
    token_version      integer      NOT NULL DEFAULT 0, -- ghi trong JWT; tăng 1 khi đăng xuất, bị khóa hoặc đổi mật khẩu để thu hồi các phiên cũ
    failed_logins      smallint     NOT NULL DEFAULT 0, -- số lần sai mật khẩu liên tiếp
    login_locked_until timestamptz, -- tạm khóa đăng nhập tới thời điểm này vì sai mật khẩu nhiều lần
    otp_hash           text, -- mã OTP đã băm; mỗi tài khoản chỉ có một mã, gửi lại thì ghi đè
    otp_expires_at     timestamptz, -- hạn dùng của mã OTP
    otp_attempts       smallint     NOT NULL DEFAULT 0, -- số lần nhập sai mã OTP hiện tại, để chặn dò mã
    age_confirmed_at   timestamptz  NOT NULL, -- thời điểm tự xác nhận từ đủ 16 tuổi, hoặc cha mẹ, người giám hộ đã đồng ý
    consent_at         timestamptz, -- thời điểm đồng ý xử lý dữ liệu; trống là chưa đồng ý
    survey_done_at     timestamptz, -- thời điểm hoàn thành khảo sát đầu vào gần nhất; trống là chưa làm
    level              cefr_level   CHECK (level BETWEEN 'A2' AND 'B2'), -- trình độ: A2, B1 hoặc B2
    goal               practice_goal, -- mục tiêu: du lịch, phỏng vấn, công việc
    field              text, -- lĩnh vực học tập hoặc công việc, có thể bỏ trống
    minutes_per_day    smallint     CHECK (minutes_per_day IN (5, 10, 15, 30)), -- thời gian luyện mỗi ngày (phút)
    self_weaknesses    text[]       NOT NULL DEFAULT '{}', -- điểm yếu tự nhận: loại lỗi ngữ pháp, vocab hoặc fluency
    settings           jsonb        NOT NULL DEFAULT '{}', -- cài đặt cá nhân (FR-ACC-05); khóa nào thiếu thì dùng giá trị mặc định
    last_active_at     timestamptz  NOT NULL DEFAULT now(), -- thời điểm hoạt động gần nhất
    created_at         timestamptz  NOT NULL DEFAULT now(), -- thời điểm tạo tài khoản
    CHECK (num_nonnulls(email, phone, google_sub) >= 1),
    CHECK (num_nonnulls(password_hash, google_sub) >= 1),
    CHECK (survey_done_at IS NULL OR num_nulls(level, goal, minutes_per_day) = 0)
);

-- ===== Luyện nói =====

-- Phiên bản của prompt nhập vai và prompt phân tích; không sửa đè, mỗi loại có đúng một bản đang dùng.
CREATE TABLE prompt_versions (
    id         bigint        GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã phiên bản
    kind       llm_call_kind NOT NULL, -- loại prompt: nhập vai hoặc phân tích
    version    integer       NOT NULL CHECK (version >= 1), -- số phiên bản, tăng dần trong từng loại
    content    text          NOT NULL CHECK (content <> ''), -- nội dung prompt, có các biến dạng {tên_biến}
    note       text          NOT NULL DEFAULT '', -- ghi chú thay đổi
    is_active  boolean       NOT NULL DEFAULT false, -- bản đang dùng cho phiên mới
    created_by bigint        REFERENCES users ON DELETE SET NULL, -- quản trị viên tạo; trống nếu nạp sẵn
    created_at timestamptz   NOT NULL DEFAULT now(), -- thời điểm tạo
    UNIQUE (kind, version)
);
CREATE UNIQUE INDEX prompt_versions_one_active ON prompt_versions (kind) WHERE is_active;

-- Tình huống hội thoại do quản trị viên soạn.
CREATE TABLE scenarios (
    id                 text            PRIMARY KEY, -- mã chữ, ví dụ restaurant_order; không đổi sau khi tạo
    status             scenario_status NOT NULL DEFAULT 'visible', -- hiển thị, ẩn hoặc đã xóa mềm
    title_vi           text            NOT NULL CHECK (title_vi <> ''), -- tên tiếng Việt
    title_en           text            NOT NULL CHECK (title_en <> ''), -- tên tiếng Anh
    level              cefr_level      NOT NULL CHECK (level BETWEEN 'A2' AND 'B2'), -- trình độ: A2, B1 hoặc B2
    goal               practice_goal   NOT NULL, -- mục tiêu: du lịch, phỏng vấn, công việc
    description_vi     text            NOT NULL CHECK (description_vi <> ''), -- mô tả
    ai_role            text            NOT NULL CHECK (ai_role <> ''), -- vai của AI
    user_role          text            NOT NULL CHECK (user_role <> ''), -- vai của người học
    opening_line       text            NOT NULL CHECK (opening_line <> ''), -- câu mở đầu của AI
    target_vocab       text[]          NOT NULL CHECK (cardinality(target_vocab) >= 1), -- từ vựng mục tiêu
    milestones         jsonb           NOT NULL CHECK (jsonb_array_length(milestones) >= 2), -- các mốc theo thứ tự, mỗi mốc gồm id (m1, m2...) và description_vi
    common_error_types error_type[]    NOT NULL DEFAULT '{}', -- loại lỗi hay gặp, dùng cho luật gợi ý
    ai_facts           text            NOT NULL DEFAULT '', -- thông tin AI được phép nói khi nhập vai, để không bịa
    created_at         timestamptz     NOT NULL DEFAULT now(), -- thời điểm tạo
    updated_at         timestamptz     NOT NULL DEFAULT now() -- thời điểm sửa gần nhất
);

-- Phiên luyện. Phiên kết thúc khi chưa có lượt nói nào thì bị xóa, nên phiên đã kết thúc luôn có tổng kết.
CREATE TABLE sessions (
    id                 bigint        GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã phiên
    user_id            bigint        NOT NULL REFERENCES users ON DELETE CASCADE, -- người học
    scenario_id        text          NOT NULL REFERENCES scenarios, -- tình huống
    scenario_snapshot  jsonb         NOT NULL, -- bản chép nội dung tình huống lúc bắt đầu; phiên chỉ đọc bản này nên không đổi khi tình huống được sửa
    mode               practice_mode NOT NULL, -- chế độ luyện tập hoặc mô phỏng thực tế
    roleplay_prompt_id bigint        NOT NULL REFERENCES prompt_versions, -- phiên bản prompt nhập vai của phiên
    analysis_prompt_id bigint        NOT NULL REFERENCES prompt_versions, -- phiên bản prompt phân tích của phiên
    started_at         timestamptz   NOT NULL DEFAULT now(), -- thời điểm bắt đầu
    ended_at           timestamptz   CHECK (ended_at >= started_at), -- thời điểm kết thúc; trống là đang diễn ra hoặc bỏ dở
    score_grammar      smallint      CHECK (score_grammar BETWEEN 0 AND 100), -- điểm ngữ pháp của phiên
    score_relevance    smallint      CHECK (score_relevance BETWEEN 0 AND 100), -- điểm mức độ phù hợp
    score_vocab        smallint      CHECK (score_vocab BETWEEN 0 AND 100), -- điểm từ vựng mục tiêu
    score_fluency      smallint      CHECK (score_fluency BETWEEN 0 AND 100), -- điểm độ trôi chảy
    summary            jsonb, -- phần còn lại của trang tổng kết: lỗi lặp lại, mốc đã đạt, câu nên nói lại
    CHECK ((ended_at IS NULL) = (summary IS NULL))
);
CREATE INDEX sessions_by_user ON sessions (user_id, started_at);

-- Lượt nói của người học và lời đáp của AI. Độ trôi chảy nằm ở đây vì tính từ mốc thời gian, không cần LLM.
CREATE TABLE turns (
    id               bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã lượt
    session_id       bigint      NOT NULL REFERENCES sessions ON DELETE CASCADE, -- phiên luyện
    turn_no          smallint    NOT NULL CHECK (turn_no >= 1), -- thứ tự lượt trong phiên; ứng dụng gửi lại cùng một lượt thì chỉ lưu một lần
    audio_path       text        NOT NULL, -- đường dẫn tệp ghi âm trong thư mục riêng của người học
    transcript       text        NOT NULL CHECK (transcript <> ''), -- câu đã nhận dạng
    words            jsonb       NOT NULL, -- mốc bắt đầu và kết thúc của từng từ
    words_per_minute smallint, -- tốc độ nói; trống nếu câu quá ngắn để đo
    long_pauses      smallint    NOT NULL DEFAULT 0, -- số lần ngừng dài
    ai_reply         text, -- lời đáp nhập vai; trống khi mọi mô hình đều lỗi, lượt được giữ để gửi lại
    created_at       timestamptz NOT NULL DEFAULT now(), -- thời điểm nói
    UNIQUE (session_id, turn_no)
);

-- ===== Đánh giá và gợi ý =====

-- Kết quả phân tích của một lượt. Mọi mô hình đều lỗi thì không có dòng nào, không lưu kết quả giả.
CREATE TABLE feedback (
    turn_id             bigint          PRIMARY KEY REFERENCES turns ON DELETE CASCADE, -- lượt nói
    praise_vi           text            NOT NULL, -- một điểm làm tốt
    corrected           text            NOT NULL, -- câu đã sửa tối thiểu
    relevance           relevance_label NOT NULL, -- mức độ phù hợp với ngữ cảnh
    relevance_reason_vi text            NOT NULL, -- giải thích mức độ phù hợp
    milestones_reached  text[]          NOT NULL DEFAULT '{}', -- mã các mốc đạt được ở lượt này
    raw                 jsonb           NOT NULL, -- đầu ra thô của LLM
    flag_note           text, -- ghi chú của quản trị viên khi đánh dấu góp ý sai
    flagged_by          bigint          REFERENCES users ON DELETE SET NULL, -- quản trị viên đánh dấu
    flagged_at          timestamptz, -- thời điểm đánh dấu; trống là không đánh dấu
    created_at          timestamptz     NOT NULL DEFAULT now(), -- thời điểm chấm xong
    CHECK (flagged_at IS NOT NULL OR num_nonnulls(flag_note, flagged_by) = 0)
);

-- Lỗi ngữ pháp của từng lượt; hồ sơ lỗi và thống kê lỗi tính từ bảng này.
CREATE TABLE errors (
    turn_id         bigint     NOT NULL REFERENCES feedback ON DELETE CASCADE, -- lượt nói đã chấm
    position        smallint   NOT NULL CHECK (position BETWEEN 1 AND 3), -- thứ tự hiển thị, lỗi làm sai nghĩa đứng trước
    error_type      error_type NOT NULL, -- loại lỗi, một trong 8 loại
    span            text       NOT NULL, -- đoạn sai
    correction      text       NOT NULL, -- đoạn sửa
    explanation_vi  text       NOT NULL, -- giải thích ngắn bằng tiếng Việt
    affects_meaning boolean    NOT NULL, -- lỗi làm sai nghĩa
    needs_context   boolean    NOT NULL, -- chỉ sai khi xét câu hỏi trước đó của AI
    PRIMARY KEY (turn_id, position)
);

-- Từ mục tiêu đã dùng ở từng lượt; từ chưa dùng suy ra từ danh sách trong scenario_snapshot.
CREATE TABLE vocab_usage (
    turn_id bigint NOT NULL REFERENCES feedback ON DELETE CASCADE, -- lượt nói đã chấm
    word    text   NOT NULL, -- từ mục tiêu đã dùng
    PRIMARY KEY (turn_id, word)
);

-- Gợi ý tình huống đã hiển thị cho người học.
CREATE TABLE recommendations (
    id          bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã gợi ý
    user_id     bigint      NOT NULL REFERENCES users ON DELETE CASCADE, -- người học
    scenario_id text        NOT NULL REFERENCES scenarios, -- tình huống được gợi ý
    reason_vi   text        NOT NULL CHECK (reason_vi <> ''), -- lý do gợi ý, hiển thị cho người học
    created_at  timestamptz NOT NULL DEFAULT now() -- thời điểm gợi ý
);
CREATE INDEX recommendations_by_user ON recommendations (user_id, created_at);

-- Nhật ký từng lần gọi LLM, kể cả lần lỗi. Không chứa nội dung câu nói; xóa tài khoản thì turn_id trống, số liệu còn.
CREATE TABLE llm_calls (
    id                bigint          GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã lời gọi
    turn_id           bigint          REFERENCES turns ON DELETE SET NULL, -- lượt nói; trống khi tài khoản đã bị xóa
    kind              llm_call_kind   NOT NULL, -- loại lời gọi: nhập vai hoặc phân tích
    model             text            NOT NULL, -- mã mô hình
    attempt           smallint        NOT NULL CHECK (attempt >= 1), -- lần gọi thứ mấy của mô hình này; từ 2 trở lên là thử lại
    status            llm_call_status NOT NULL, -- thành công, hết thời gian, JSON không hợp lệ, lỗi khác
    prompt_version_id bigint          NOT NULL REFERENCES prompt_versions, -- phiên bản prompt đã dùng
    latency_ms        integer         NOT NULL CHECK (latency_ms >= 0), -- độ trễ (mili giây)
    tokens_in         integer         NOT NULL DEFAULT 0, -- số token vào; 0 nếu lời gọi không trả về
    tokens_out        integer         NOT NULL DEFAULT 0, -- số token ra; 0 nếu lời gọi không trả về
    cost_usd          numeric(10, 6)  NOT NULL DEFAULT 0, -- chi phí (USD)
    created_at        timestamptz     NOT NULL DEFAULT now() -- thời điểm gọi
);
CREATE INDEX llm_calls_by_turn ON llm_calls (turn_id);
CREATE INDEX llm_calls_by_time ON llm_calls (created_at);

-- ===== Ôn tập =====

-- Nội dung lộ trình ôn tập, nạp từ tệp dữ liệu. Không xóa dòng, chỉ tắt is_active, vì tiến độ trỏ tới mã.
CREATE TABLE learning_items (
    id         text          PRIMARY KEY, -- mã cố định, ví dụ v_a1_greet
    kind       learning_kind NOT NULL, -- bài từ vựng, chủ điểm ngữ pháp hoặc âm IPA
    level      cefr_level, -- cấp độ A1–C2; âm IPA không có cấp độ
    title_vi   text          NOT NULL CHECK (title_vi <> ''), -- tên bài, tên chủ điểm hoặc ký hiệu âm
    icon       text, -- mã biểu tượng của bài từ vựng
    content    jsonb         NOT NULL, -- danh sách từ của bài; giải thích và ví dụ; từ ví dụ của âm
    error_type error_type, -- loại lỗi liên quan của chủ điểm ngữ pháp, có thể trống
    position   smallint      NOT NULL, -- thứ tự hiển thị trong cấp độ hoặc trong nhóm âm
    is_active  boolean       NOT NULL DEFAULT true, -- còn dùng
    CHECK ((level IS NULL) = (kind = 'ipa_sound')),
    CHECK (error_type IS NULL OR kind = 'grammar_topic')
);

-- Tiến độ của người học ở từng bài hoặc chủ điểm đã mở.
CREATE TABLE learning_progress (
    user_id        bigint      NOT NULL REFERENCES users ON DELETE CASCADE, -- người học
    item_id        text        NOT NULL REFERENCES learning_items, -- bài hoặc chủ điểm
    cards_seen     smallint    NOT NULL DEFAULT 0 CHECK (cards_seen >= 0), -- số thẻ đã xem (từ vựng)
    practice_best  smallint    CHECK (practice_best BETWEEN 0 AND 100), -- điểm luyện tập cao nhất (%); từ 80 là xong bài
    dictation_best smallint    CHECK (dictation_best BETWEEN 0 AND 100), -- điểm nghe viết cao nhất (%)
    learned_at     timestamptz, -- thời điểm đánh dấu đã học (ngữ pháp); trống là đang học
    started_at     timestamptz NOT NULL DEFAULT now(), -- thời điểm mở lần đầu
    updated_at     timestamptz NOT NULL DEFAULT now(), -- thời điểm cập nhật gần nhất
    PRIMARY KEY (user_id, item_id)
);

-- Mỗi ngày có học là một dòng, ghi khi kết thúc phiên luyện hoặc xong một bước ôn tập; chuỗi ngày học tính từ đây.
CREATE TABLE study_days (
    user_id    bigint NOT NULL REFERENCES users ON DELETE CASCADE, -- người học
    study_date date   NOT NULL DEFAULT (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date, -- ngày học theo giờ Việt Nam
    PRIMARY KEY (user_id, study_date)
);

-- ===== Quản trị =====

-- Cấu hình hệ thống dạng khóa – giá trị: mô hình chính, thứ tự dự phòng, thời gian chờ, temperature.
CREATE TABLE system_settings (
    key        text        PRIMARY KEY, -- tên cấu hình
    value      jsonb       NOT NULL, -- giá trị
    updated_by bigint      REFERENCES users ON DELETE SET NULL, -- quản trị viên sửa gần nhất
    updated_at timestamptz NOT NULL DEFAULT now() -- thời điểm sửa gần nhất
);

-- Nhật ký thao tác ghi của quản trị viên (FR-ADM-03). Không ghi dữ liệu cá nhân của người học vào before, after.
CREATE TABLE admin_audit_log (
    id          bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- mã nhật ký
    admin_id    bigint      REFERENCES users ON DELETE SET NULL, -- quản trị viên thực hiện
    action      text        NOT NULL, -- thao tác, ví dụ scenario.update
    target_type text        NOT NULL, -- loại đối tượng: tình huống, tài khoản, cấu hình, prompt, góp ý
    target_id   text        NOT NULL, -- mã đối tượng
    before      jsonb, -- giá trị trước khi sửa; trống khi thêm mới
    after       jsonb, -- giá trị sau khi sửa; trống khi xóa
    created_at  timestamptz NOT NULL DEFAULT now() -- thời điểm thực hiện
);
