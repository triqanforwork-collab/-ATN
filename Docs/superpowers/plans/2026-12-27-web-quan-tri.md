# Kế hoạch web quản trị: PB-42, PB-43, PB-44, PB-45, PB-47

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sáu trang quản trị (Tình huống, Người dùng, Tổng quan, Phiên luyện, Theo dõi AI, Prompt) đăng nhập thật, đọc và ghi CSDL thật.

**Architecture:** `backend/app/admin.py` giữ đăng nhập, phân quyền, nhật ký và các API có ghi; `backend/app/admin_stats.py` giữ các API chỉ đọc số liệu. Web quản trị gọi qua `AdminApi`, dùng chung lớp gọi HTTP với ứng dụng người học. Mỗi PB làm trọn từ API tới trang web; trang chưa nối thì chưa có trong menu.

**Tech Stack:** FastAPI, psycopg 3 (SQL thẳng), PostgreSQL 16; Flutter web, `http`, `flutter_secure_storage`, `web` (đã có sẵn dạng gián tiếp).

**Spec:** `Docs/superpowers/specs/2026-12-27-web-quan-tri-design.md`; SRS mục 3.10, 6.3.

**Điều kiện bắt đầu:** đợt PB-29..PB-34 đã commit xong và cây làm việc sạch ở các tệp ghi dưới đây. Đọc lại các tệp đó trước khi sửa: đợt kia có thể đã đổi tên hàm hoặc thêm trường.

| Việc | Điểm | Task | Tiêu chí chấp nhận (Sheet) |
|---|---|---|---|
| PB-42 | 3 | 1, 2, 3 | Thêm, sửa đủ trường; thiếu trường hoặc dưới 2 mốc thì không lưu và báo đúng trường; ẩn, hiện lại; xóa phải xác nhận, phiên cũ còn nguyên; không phải admin thì bị từ chối |
| PB-43 | 2 | 4 | Danh sách, tìm, lọc; khóa thu hồi phiên đang mở; mở khóa thì dữ liệu còn nguyên; không lộ mật khẩu |
| PB-44 | 3 | 5 | Đủ các con số, biểu đồ 14 ngày, tỉ lệ hai chế độ cộng 100%, xếp hạng lỗi; khớp truy vấn thẳng |
| PB-45 | 5 | 6, 7 | Xem từng lượt kèm JSON thô; số liệu từng mô hình khớp `llm_calls`; CSV đúng cột, đủ dòng, không có dữ liệu cá nhân |
| PB-47 | 3 | 8, 9 | Đánh dấu và lọc lượt góp ý sai; prompt theo phiên bản, đổi bản đang dùng phải xác nhận, chỉ áp dụng cho phiên mới |

## Global Constraints

- Không sửa `backend/db/schema.sql`.
- Không thêm thư viện Python. Flutter chỉ chuyển `web` từ gián tiếp thành trực tiếp.
- Hết phiên quản trị sau 30 phút không thao tác, tối đa 12 giờ; 20 dòng mỗi trang; cảnh báo từ 1%.
- Mọi API `/admin` trừ `/admin/login` khai báo `admin: CurrentAdmin`, đặt trước `db`.
- Danh sách trả `{"items": [...], "total": n}`; phân trang bằng `page` (từ 1) và `page_size` (1–100, mặc định 20).
- Lỗi báo bằng `ApiError(status, code, message_vi)`. Log không có câu nói, email, số điện thoại.
- Chữ giao diện tiếng Việt, chỉ viết hoa chữ đầu câu và tên riêng.
- Commit nhỏ, bắt đầu bằng mã việc, chỉ thêm đúng tệp mình sửa (`git commit -- <tệp>`). Google Sheet và trạng thái "Xong" chỉ sinh viên đổi.

## Review Focus

- CSDL trống (máy chủ mới cài): trang Tổng quan và Theo dõi AI hiện 0 hoặc trạng thái rỗng, không vỡ. `MiniBarChart` hiện chia cho giá trị lớn nhất nên sẽ hỏng khi mọi ngày bằng 0 (Task 5).
- Mã mô hình không có trong bảng tên: hiện nguyên mã. `modelById` hiện báo lỗi khi gặp mã lạ (Task 7).
- Máy chủ báo lỗi khi đang lưu tình huống: hộp thoại giữ nguyên những gì đã nhập (Task 3).
- Quản trị viên để máy quá 30 phút rồi bấm Lưu trong hộp thoại: về màn đăng nhập kèm lý do, không còn hộp thoại treo (Task 3).
- Lượt chưa chấm được hoặc phiên chưa kết thúc: hiện "Chưa chấm được" và "–", không hiện điểm 0 (Task 6).

---

### Task 1: Đăng nhập quản trị, phân quyền, dữ liệu mẫu (PB-42)

**Files:** Create `backend/app/admin.py`, `backend/tests/sample_data.py`, `backend/tests/test_admin.py`; Modify `backend/app/auth.py`, `backend/app/account.py` (tách phần kiểm tra mật khẩu khỏi `login`), `backend/app/main.py` (thêm router), `compose.yaml` (`WEB_ORIGINS` thêm `http://127.0.0.1:8766,http://localhost:8766`), `backend/README.md`

**Produces:**
- `auth.py`: `ADMIN = "admin"`, `LIFETIME[ADMIN] = timedelta(hours=12)`; `current_user` nhận cả JWT `app` lẫn `admin`, trả thêm `role` và `kind`; `CurrentAdmin`
- `account.py`: `async def check_login(who: Credentials, db, admin: bool = False) -> dict`
- `admin.py`: `async def audit(db, admin: dict, action: str, target_type: str, target_id, before: dict | None, after: dict | None) -> None`
- `sample_data.py`: `fill(conn: psycopg.Connection) -> None`, `clear(conn) -> None`; chạy tay `python tests/sample_data.py` để nạp vào CSDL dev, thêm `--xoa` để gỡ

**Dữ liệu mẫu** (đánh dấu bằng `users.settings = {"mau": true}` để gỡ được mà không đụng người dùng thật):

- 32 người học, đã làm khảo sát và đồng ý xử lý dữ liệu. Trình độ: số 1–12 A2, 13–24 B1, 25–32 B2. Số 1–24 dùng email `mau01@example.com`…, 25–28 dùng số `+84900000025`…`28`, 29–32 dùng Google kèm email. Số 5 và 17 bị khóa. Số 7 tên "Đặng Ánh Mẫu", còn lại "Người mẫu 01"… Mật khẩu `matkhau-mau`, băm một lần rồi dùng chung.
- 41 phiên có lượt nói (26 luyện tập, 15 mô phỏng), bắt đầu lúc 00:05 giờ Việt Nam. Số phiên 14 ngày, cuối là hôm nay: `3 0 2 4 1 5 0 2 3 1 4 2 0 3`; thêm 10 phiên cách đây 20 ngày, 1 phiên cách đây 40 ngày. 30 phiên đầu đã kết thúc, điểm 80, 90, 70, 60. Thêm 1 phiên không có lượt nào.
- 101 lượt: 20 phiên có 3 lượt, 20 phiên có 2 lượt, phiên 40 ngày trước có 1 lượt. 3 lượt chưa chấm và không có lỗi. Lỗi trong 30 ngày: `article` 30, `tense` 20, `preposition` 10; lượt cũ có một lỗi `plural`.
- 205 lời gọi. Trong 30 ngày có 200, độ trễ lời gọi thứ i của mỗi mô hình là 20 × i mili giây:

| Mô hình | Nhập vai | Phân tích | Hỏng |
|---|---|---|---|
| `gemini-3.5-flash-lite` | 50, mỗi lần 0,0003 USD | 50, mỗi lần 0,0009 USD | 1 `timeout` nhập vai, 2 `error` phân tích, đều 0 USD |
| `gpt-6-luna` | 30, 0,0001 USD | 30, 0,0004 USD | 1 `invalid_json` phân tích, vẫn tính tiền |
| `claude-haiku-5-5` | 0 | 40, 0,0005 USD | 0 |

  5 lời gọi Gemini cách đây 40 ngày, mỗi lần 1 USD, để bắt lỗi quên lọc kỳ.

- [x] **Step 1: Viết `sample_data.py` và phần đầu `test_admin.py`.** Cách dựng và các hàm `sql`, `failed` như `test_account.py`, CSDL riêng `weesay_test_admin`, đặt `GEMINI_MODEL=gemini-3.5-flash-lite`, `AUDIO` là thư mục tạm gán vào `conversation.AUDIO_DIR`; `qt@example.com` tên "Quản Trị", mật khẩu như dữ liệu mẫu. Hàm phụ cho cả các task sau: `call(method, path, token=None, **body)`, `login(identifier)` qua `/auth/login`, `start(token, scenario_id) -> int` mở phiên chế độ luyện tập, `snapshot(session_id)`, `roleplay_prompt(session_id)`, `count(bảng, user_id=None)`, `every_page(path)`, `turn(turn_id)` lấy từ chi tiết phiên. Các bài chỉ đọc số liệu (Task 5, 6, 7) đặt trước các bài có ghi (Task 2, 4, 8, 9)

```python
who = lambda identifier, password="matkhau-mau": call("POST", "/admin/login", identifier=identifier, password=password)
r = await who("qt@example.com")
assert r.status_code == 200 and r.json()["admin"]["full_name"] == "Quản Trị"
QT = r.json()["token"]
HV, HV2, QT_APP = [(await login(x)).json()["token"] for x in ("mau01@example.com", "mau02@example.com", "qt@example.com")]

# TC-ADM-01: người học, tài khoản khóa, không có tài khoản, sai mật khẩu nhận cùng một câu.
rs = [await who("mau01@example.com"), await who("mau05@example.com"), await who("khong@example.com"), await who("qt@example.com", "sai")]
assert {(r.status_code, r.text) for r in rs} == {(401, rs[0].text)} and "Email hoặc mật khẩu không đúng" in rs[0].text

# TC-NFR-07: quét mọi API quản trị đang có, API thêm sau này tự được kiểm tra.
for path, methods in app.openapi()["paths"].items():
    if path.startswith("/api/v1/admin/") and not path.endswith("/login"):
        url = re.sub(r"\{\w+\}", "1", path.removeprefix("/api/v1"))
        for method in methods:
            assert (await call(method.upper(), url)).status_code == 401, (method, url)
            for token in (HV, QT_APP):
                assert (await call(method.upper(), url, token)).status_code == 403, (method, url)

# TC-ADM-02: để yên 31 phút thì hết phiên, 29 phút thì còn; phiên của ứng dụng người học không bị ảnh hưởng.
idle = lambda minutes: sql("UPDATE users SET last_active_at = now() - make_interval(mins => %s)", minutes)
await idle(29); assert (await call("GET", "/me", QT)).status_code == 200
await idle(31); assert failed(await call("GET", "/me", QT), 401, "unauthorized")
await idle(31); assert (await call("GET", "/me", HV)).status_code == 200
await idle(0)                                                    # các bài sau dùng tiếp QT
```

- [x] **Step 2: Chạy, thấy hỏng** `docker compose exec backend python tests/test_admin.py` → `404` ở `/admin/login`
- [x] **Step 3: Sửa `auth.py`.** Điều kiện hết phiên nằm ngay trong câu `UPDATE ... SET last_active_at = now()`: thêm `AND (%s = 'app' OR last_active_at > now() - interval '30 minutes')`. `current_admin` nhận `CurrentUser`, báo `ApiError(403, "forbidden", "Tài khoản này không có quyền quản trị.")` khi `kind` khác `admin` hoặc `role` khác `admin`.
- [x] **Step 4: Tách `check_login`.** Vai trò kiểm tra ngay trong `WHERE` của câu đếm lần sai (`AND (NOT %(admin)s OR role = 'admin')`), nên người không phải quản trị viên đi đúng nhánh "không có tài khoản" và mất cùng thời gian băm. Đúng mật khẩu thì đặt lại cả `last_active_at = now()`.
- [x] **Step 5: Viết `admin.py`** với `POST /admin/login` trả `{"token", "admin": {"id", "full_name", "email"}}` và `audit()`.
- [x] **Step 6: README:** mục "Tạo quản trị viên" (đăng ký tài khoản, rồi `docker compose exec db psql -U weesay -c "UPDATE users SET role = 'admin' WHERE email = '...'"`) và mục "Dữ liệu mẫu".
- [x] **Step 7:** `test_admin.py`, `test_account.py`, `test_api.py`, `test_conversation.py` đều đạt; commit `PB-42: đăng nhập và phân quyền quản trị`

### Task 2: API tình huống (PB-42)

**Files:** Modify `backend/app/admin.py`, `backend/tests/test_admin.py`

**Produces:**
- `GET /admin/scenarios` → mọi cột của `scenarios` trừ `created_at`, thêm `sessions: int`; bỏ tình huống đã xóa; mới sửa đứng trước; không phân trang
- `POST /admin/scenarios` (201), `PUT /admin/scenarios/{id}` nhận `ScenarioContent`, trả dòng vừa lưu. `milestones` gửi lên là danh sách mô tả, máy chủ đánh mã `m1`, `m2`…
- `PATCH /admin/scenarios/{id}/status` nhận `{"status": "visible" | "hidden" | "deleted"}`, trả 204
- Nhật ký: `scenario.create`, `scenario.update`, `scenario.status`

- [x] **Step 1: Viết test**

```python
moi = {"title_vi": " Mua SIM ", "title_en": "Buying a SIM card", "level": "A2", "goal": "travel",
       "description_vi": "Mua SIM ở sân bay", "ai_role": "shop assistant", "user_role": "traveller",
       "opening_line": "Hi! Need a SIM?", "target_vocab": ["menu", "Menu", "bill"],
       "milestones": ["Chào hỏi", "Hỏi giá"], "common_error_types": ["article"], "ai_facts": "A SIM costs 10 dollars."}
r = await call("POST", "/admin/scenarios", QT, **moi)
assert r.status_code == 201 and (r.json()["id"], r.json()["title_vi"]) == ("buying_a_sim_card", "Mua SIM")
assert [m["id"] for m in r.json()["milestones"]] == ["m1", "m2"] and r.json()["target_vocab"] == ["menu", "bill"]
assert (await call("POST", "/admin/scenarios", QT, **moi)).json()["id"] == "buying_a_sim_card_2"

# TC-ADM-05: thiếu từng trường bắt buộc, hoặc chỉ có 1 mốc thì không lưu và nêu đúng trường.
for field in ("title_vi", "title_en", "description_vi", "ai_role", "user_role", "opening_line"):
    r = await call("POST", "/admin/scenarios", QT, **moi | {field: "  "})
    assert failed(r, 422, "invalid_input") and field in r.json()["message_vi"]
for field, value in (("target_vocab", []), ("milestones", ["một"]), ("milestones", ["một", " "]), ("level", "C1")):
    r = await call("POST", "/admin/scenarios", QT, **moi | {field: value})
    assert failed(r, 422, "invalid_input") and field in r.json()["message_vi"]
assert (await call("POST", "/admin/scenarios", QT, **moi | {"title_en": "買い物"})).json()["id"] == "scenario"

# TC-ADM-06, 07, 08
sid = await start(HV, "restaurant_order")                        # phiên bắt đầu trước khi sửa
await call("PUT", "/admin/scenarios/restaurant_order", QT, **moi)
assert (await snapshot(sid))["opening_line"] != moi["opening_line"]
assert (await snapshot(await start(HV, "restaurant_order")))["opening_line"] == moi["opening_line"]
for status, code in (("hidden", 404), ("visible", 201), ("deleted", 404)):
    assert (await call("PATCH", "/admin/scenarios/restaurant_order/status", QT, status=status)).status_code == 204
    assert (await call("POST", "/sessions", HV, scenario_id="restaurant_order", mode="practice")).status_code == code
assert "restaurant_order" not in [s["id"] for s in (await call("GET", "/admin/scenarios", QT)).json()["items"]]
assert await snapshot(sid)                                       # phiên cũ còn nguyên
assert failed(await call("PATCH", "/admin/scenarios/restaurant_order/status", QT, status="visible"), 404, "not_found")
assert (await sql("SELECT count(*) AS n FROM admin_audit_log WHERE target_id = 'restaurant_order'"))[0]["n"] == 4
```

- [x] **Step 2: Chạy, thấy hỏng** (404)
- [x] **Step 3: Viết API.** `ScenarioContent`: chuỗi cắt khoảng trắng, tối thiểu 1 ký tự, tên tối đa 100, còn lại 2.000; `target_vocab` 1–30, bỏ từ trùng không phân biệt hoa thường, giữ bản đầu; `milestones` 2–10; `ai_facts` được để trống. Mã: tên tiếng Anh bỏ dấu bằng `unicodedata`, chữ thường, ký tự khác `a-z0-9` thành `_`, tối đa 50; rỗng thì dùng `scenario`; trùng thì thêm `_2`, `_3` bằng `INSERT ... ON CONFLICT DO NOTHING`.
- [x] **Step 4: Chạy lại, đạt.** `GET /scenarios` của PB-30 đã có thì thêm một dòng kiểm tra tình huống ẩn không nằm trong đó.
- [x] **Step 5: Commit** `PB-42: API quản lý tình huống`

### Task 3: Web: đăng nhập, khung và trang Tình huống (PB-42)

**Files:** Create `lib/data/api_client.dart`, `lib/admin/admin_api.dart`, `test/admin_test.dart`; Modify `lib/data/api.dart` (đợt PB-30 đổi tên từ `auth_api.dart`), `lib/main_admin.dart`, `lib/admin/admin_shell.dart`, `lib/admin/admin_content_pages.dart`, `lib/admin/admin_widgets.dart`, `lib/admin/admin_data.dart`, `lib/models/scenario.dart` (đều trong `prototype/app/`)

**Produces:**
- `ApiClient([http.Client?])`: phần gửi và báo lỗi tách nguyên từ `_send`, `_call` của lớp `Api`, thêm `Future<Uint8List> bytes(...)` cho tệp CSV; `ApiException` chuyển sang đây, `api.dart` export lại nên các màn khác không phải đổi import
- `class AdminApi extends ChangeNotifier`: `bool get signedIn`, `String get name`, `String get email`, `bool expired`, `Future<void> restore()`, `login(email, password)`, `logout()`, `scenarios()`, `saveScenario(Scenario, {required bool isNew})`, `setScenarioStatus(String id, String status)`
- `AdminLoader<T>({required Future<T> Function() load, required Widget Function(BuildContext, T, VoidCallback reload) builder})` trong `admin_widgets.dart`: vòng chờ, câu lỗi kèm nút Thử lại
- `Scenario`: thêm `aiFacts` (mặc định `''`), `toJson()`

- [x] **Step 1: Viết `admin_test.dart`** (`MockClient` trả đúng dạng của Task 1, 2; cửa sổ 1440×900; màn đăng nhập có linh vật động nên dùng `pump`, không dùng `pumpAndSettle`). Các bài:
  - `sai mật khẩu`: hiện câu của máy chủ, vẫn ở màn đăng nhập
  - `đăng nhập xong`: menu chỉ có trang đã nối, chân menu hiện tên thật; không còn chữ "Bản mẫu"
  - `mở lại trang`: có token đã lưu thì vào thẳng khung quản trị
  - `hết phiên giữa hộp thoại`: đang mở biểu mẫu, bấm Lưu nhận 401 → không còn `Dialog`, màn đăng nhập hiện "Phiên quản trị đã hết hạn, bạn đăng nhập lại nhé."
  - `thiếu trường`: để trống tên tiếng Việt, 1 mốc cộng một dòng trống → "Không được để trống", "Cần ít nhất 2 mốc", không có lời gọi POST
  - `lưu bị lỗi`: máy chủ trả 503 → hộp thoại còn mở, chữ đã nhập còn nguyên, có câu lỗi
  - `sửa giữ thông tin AI`: mở tình huống có `ai_facts`, đổi tên, lưu → nội dung PUT vẫn có `ai_facts` cũ
  - `xóa`: Hủy thì không gọi, xác nhận thì PATCH `{"status": "deleted"}`
- [x] **Step 2: Chạy, thấy hỏng** `flutter test test/admin_test.dart`
- [x] **Step 3: Tách `ApiClient`**, chạy `flutter test` để chắc chắn ứng dụng người học không đổi.
- [x] **Step 4: Viết `AdminApi`.** Token, tên, email lưu ở khóa `admin_session` của secure storage. Mọi lời gọi nhận 401 (trừ lúc đăng nhập) thì xóa token, `expired = true`, `notifyListeners()`. `AdminApp` nghe `AdminApi`: đổi giữa màn đăng nhập và khung quản trị, trước khi đổi thì `popUntil((r) => r.isFirst)` để đóng hộp thoại. Đăng xuất gọi `/auth/logout`, mất mạng vẫn xóa token trên máy.
- [x] **Step 5: Nối trang Tình huống,** thêm ô "Thông tin AI được dùng" (chú thích "AI chỉ được nói những điều ghi ở đây"), bộ đếm mốc bỏ dòng trống, tìm theo tên hai thứ tiếng ở máy khách. `_destinations` chỉ còn trang này; xóa phần tình huống giả khỏi `AdminStore`.
- [x] **Step 6:** `flutter analyze` sạch, `flutter test` đạt
- [x] **Step 7: Bấm thử:** `flutter build web -t lib/main_admin.dart -o build/admin_web`, chạy cấu hình `weesay-admin-web`, đi hết TC-ADM-01, 02, 04, 05, 07, 08 trên trình duyệt; thử cả cửa sổ 1024 điểm ảnh
- [x] **Step 8: Commit** `PB-42: web quản trị đăng nhập thật và quản lý tình huống`

### Task 4: Người dùng (PB-43)

**Files:** Modify `backend/app/admin.py`, `backend/app/account.py`, `backend/tests/test_admin.py`, `lib/admin/admin_api.dart`, `lib/admin/admin_people_pages.dart`, `lib/admin/admin_widgets.dart`, `test/admin_test.dart`

**Produces:**
- `GET /admin/users?q=&level=&status=active|locked&page=&page_size=` → mỗi dòng `{id, full_name, contact, provider: "google"|"email"|"phone", level, goal, sessions, last_active_at, is_locked}`, hoạt động gần nhất đứng trước
- `PATCH /admin/users/{id}` nhận `{"is_locked": bool}`, trả 204; `DELETE /admin/users/{id}` trả 204
- `account.py`: `async def delete_account(user_id: int, db) -> None` (PB-48 dùng lại)
- `PagerBar({required int total, required int page, required ValueChanged<int> onPage})`
- Nhật ký: `user.lock`, `user.unlock`, `user.delete`

- [x] **Step 1: Viết test máy chủ**

```python
users = lambda **q: call("GET", "/admin/users?" + urlencode(q), QT)
r = (await users()).json(); assert (r["total"], len(r["items"])) == (32, 20)     # TC-ADM-09, không tính quản trị viên
assert len((await users(page=2)).json()["items"]) == 12
for q, n in (("ĐẶNG", 1), ("mau03@", 1), ("0900 000 025", 1), ("900000025", 1), ("100%", 0), ("_", 0)):
    assert (await users(q=q)).json()["total"] == n, q
assert (await users(level="B1", status="locked")).json()["total"] == 1
assert not re.search("password|argon2|otp|weakness|minutes_per_day|google_sub", (await users()).text)

# TC-ADM-10: khóa là phiên đang mở hết hiệu lực; mở khóa thì dữ liệu còn nguyên.
before = await count("sessions", hv)
assert (await call("PATCH", f"/admin/users/{hv}", QT, is_locked=True)).status_code == 204
assert (await call("GET", "/me", HV)).status_code == 401 and (await login("mau01@example.com")).status_code == 401
await call("PATCH", f"/admin/users/{hv}", QT, is_locked=False)
assert (await login("mau01@example.com")).status_code == 200 and await count("sessions", hv) == before
assert failed(await call("PATCH", f"/admin/users/{qt}", QT, is_locked=True), 404, "not_found")   # không khóa được quản trị viên

# TC-ADM-11: hv có sẵn một tệp trong thư mục AUDIO tạm. Xóa tệp hỏng thì tài khoản còn nguyên.
with patch("app.account.shutil.rmtree", side_effect=OSError):
    assert failed(await call("DELETE", f"/admin/users/{hv}", QT), 500, "delete_failed")
assert await count("sessions", hv) == before
calls = await count("llm_calls")
assert (await call("DELETE", f"/admin/users/{hv}", QT)).status_code == 204
assert not (AUDIO / str(hv)).exists() and await count("sessions", hv) == 0 and await count("llm_calls") == calls
assert "mau01" not in str(await sql("SELECT * FROM admin_audit_log"))
```

- [x] **Step 2: Chạy, thấy hỏng**
- [x] **Step 3: Viết API.** Tìm bằng `strpos(lower(cột), lower(q)) > 0` nên `%` và `_` không phải ký tự đại diện; so với số điện thoại thì bỏ khoảng trắng, dấu chấm, gạch nối và số 0 đầu của `q`, chỉ so khi phần còn lại toàn chữ số. `delete_account`: `DELETE FROM users`, rồi `shutil.rmtree(conversation.AUDIO_DIR / str(user_id))` nếu thư mục có, trước khi giao dịch được lưu; gặp `OSError` thì báo `ApiError(500, "delete_failed", ...)` để cả giao dịch bị hủy.
- [x] **Step 4: Chạy lại, đạt**
- [x] **Step 5: Viết test web:** gõ tìm chờ 300 ms mới gọi một lần; đổi bộ lọc thì về trang 1; không có kết quả thì gợi ý bỏ bớt bộ lọc; khóa và xóa phải xác nhận, hộp thoại xóa có câu "không khôi phục được"
- [x] **Step 6: Nối trang Người dùng,** thêm vào menu, xóa `AdminUser` giả; `flutter analyze`, `flutter test`; bấm thử TC-ADM-09..11 với dữ liệu mẫu
- [x] **Step 7: Commit** `PB-43: quản lý người dùng`

### Task 5: Tổng quan (PB-44)

**Files:** Create `backend/app/admin_stats.py`; Modify `backend/app/main.py`, `backend/tests/test_admin.py`, `lib/admin/admin_api.dart`, `lib/admin/admin_overview_page.dart`, `lib/admin/admin_widgets.dart`, `test/admin_test.dart`

**Produces:**
- `admin_stats.py`: `def since(days: int) -> str`, đoạn SQL cho 00:00 giờ Việt Nam của ngày đầu kỳ
- `GET /admin/overview` → `{users: {total, active}, sessions: {total, last_7_days}, visible_scenarios, ai_cost_usd, sessions_by_day: [{date, count} × 14], modes: {practice, simulation}, errors: [{type, count}]}`

- [x] **Step 1: Viết test** trên dữ liệu mẫu mới nạp, trước các bài có ghi

```python
o = (await call("GET", "/admin/overview", QT)).json()
assert o["users"] == {"total": 32, "active": 30} and o["sessions"] == {"total": 41, "last_7_days": 15}
assert [d["count"] for d in o["sessions_by_day"]] == [3, 0, 2, 4, 1, 5, 0, 2, 3, 1, 4, 2, 0, 3]
assert o["sessions_by_day"][-1]["date"] == datetime.now(ZoneInfo("Asia/Ho_Chi_Minh")).date().isoformat()
assert o["modes"] == {"practice": 26, "simulation": 15} and o["visible_scenarios"] == 15
assert [(e["type"], e["count"]) for e in o["errors"]] == [("article", 30), ("tense", 20), ("preposition", 10)]
assert round(o["ai_cost_usd"], 6) == 0.0929
```

  Chạy thêm một lần trên CSDL chỉ có 15 tình huống: mọi số là 0, `sessions_by_day` vẫn đủ 14 ngày, `errors` rỗng.

- [x] **Step 2: Chạy, thấy hỏng**
- [x] **Step 3: Viết API.** `since(n)` phải ép kiểu: `((now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - (n-1))::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh'`. Bỏ `::timestamp` thì lệch 7 giờ (đã thử trên PostgreSQL 16). 14 ngày lấy từ `generate_series` rồi `LEFT JOIN`, để ngày không có phiên vẫn hiện 0.
- [x] **Step 4: Chạy lại, đạt**
- [x] **Step 5: Viết test web:** 63% và 37%, cộng đúng 100 (phần thứ hai lấy 100 trừ phần đầu); mọi số bằng 0 thì trang vẫn vẽ, tỉ lệ hiện "Chưa có phiên luyện nào."; lỗi hiện tên tiếng Việt
- [x] **Step 6: Nối trang,** đặt đầu menu và là trang mặc định; `MiniBarChart` lấy số chia tối thiểu là 1; tạm bỏ khối "Cần xem lại" (Task 8 thêm lại bằng dữ liệu thật)
- [x] **Step 7:** `flutter analyze`, `flutter test`; bấm thử TC-ADM-12, đối chiếu bằng truy vấn tay; commit `PB-44: trang tổng quan`

### Task 6: Xem lại phiên luyện (PB-45)

**Files:** Modify `backend/app/admin_stats.py`, `backend/app/conversation.py`, `backend/tests/test_admin.py`, `lib/admin/admin_api.dart`, `lib/admin/admin_people_pages.dart`, `test/admin_test.dart`

**Produces:**
- `conversation.py`: `def light(relevance: str, errors: list) -> Literal["green", "yellow"]`, tách từ `get_feedback`
- `GET /admin/sessions?mode=&flagged=true&page=&page_size=` → mỗi dòng `{id, started_at, user_name, scenario_title_vi, mode, turns, score, models: [str], flagged: int}`; `score` là trung bình 4 điểm, trống khi phiên chưa có điểm; bỏ phiên không có lượt nào; mới nhất đứng trước
- `GET /admin/sessions/{id}` → các trường trên, thêm `turns: [{id, turn_no, transcript, ai_reply, status, relevance: {label, reason_vi}, errors, vocab_used, words_per_minute, long_pauses, praise_vi, corrected, raw, flag}]`; lượt chưa chấm thì các trường góp ý là `null`

- [ ] **Step 1: Viết test**

```python
r = (await call("GET", "/admin/sessions", QT)).json(); assert (r["total"], len(r["items"])) == (41, 20)
assert (await call("GET", "/admin/sessions?mode=simulation", QT)).json()["total"] == 15
assert (await call("GET", "/admin/sessions?flagged=true", QT)).json()["total"] == 0
assert {s["score"] for s in await every_page("/admin/sessions")} == {75, None}
turns = [t for s in await every_page("/admin/sessions") for t in (await call("GET", f"/admin/sessions/{s['id']}", QT)).json()["turns"]]
assert len(turns) == 101 and [t["status"] for t in turns].count(None) == 3
assert all(t["raw"] is None and t["errors"] is None for t in turns if t["status"] is None)
assert all(t["status"] == "yellow" for t in turns if t["errors"])
assert failed(await call("GET", "/admin/sessions/999999", QT), 404, "not_found")
```

- [ ] **Step 2: Chạy, thấy hỏng; Step 3: Viết API.** Tên tình huống lấy từ `scenario_snapshot`, vì tình huống có thể đã đổi tên hoặc bị xóa. `models` là các mô hình có lời gọi phân tích `ok` của phiên. Chạy lại cả `test_conversation.py`.
- [ ] **Step 4: Viết test web:** phiên không có điểm hiện "–"; lượt chưa chấm hiện "Chưa chấm được", không có 4 tiêu chí; JSON thô thụt dòng, chọn chép được, không sửa được
- [ ] **Step 5: Nối trang,** thêm vào menu, xóa `AdminSession` giả; `flutter analyze`, `flutter test`; bấm thử TC-ADM-14
- [ ] **Step 6: Commit** `PB-45: xem lại phiên luyện`

### Task 7: Theo dõi AI và xuất CSV (PB-45)

**Files:** Create `lib/admin/save_file.dart` (bản cho máy chạy test), `lib/admin/save_file_web.dart`; Modify `backend/app/admin_stats.py`, `backend/tests/test_admin.py`, `prototype/app/pubspec.yaml`, `lib/admin/admin_api.dart`, `lib/admin/admin_ai_pages.dart`, `test/admin_test.dart`

**Produces:**
- `GET /admin/llm/stats` → `items: [{model, is_primary, calls, p50_ms, p95_ms, errors, timeouts, invalid_json, tokens_in, tokens_out, cost_usd, cost_per_1000_turns, warn}]`; `is_primary` so với `GEMINI_MODEL` cho tới khi PB-46 có cấu hình
- `GET /admin/llm/calls?page=` → `{created_at, model, kind, attempt, status, latency_ms, tokens_in, tokens_out, cost_usd}`, mới nhất đứng trước, kỳ 30 ngày
- `GET /admin/llm/calls.csv` → `text/csv; charset=utf-8`
- `void saveFile(String name, List<int> bytes)`, chọn bản bằng `import 'save_file.dart' if (dart.library.js_interop) 'save_file_web.dart'`

- [ ] **Step 1: Viết test máy chủ** (TC-ADM-15, 16; các số dưới đây tính tay từ bảng ở Task 1)

```python
s = {m["model"]: m for m in (await call("GET", "/admin/llm/stats", QT)).json()["items"]}
pick = lambda m, *keys: tuple(s[m][k] for k in keys)
assert pick("gemini-3.5-flash-lite", "calls", "p50_ms", "p95_ms", "errors", "timeouts", "invalid_json", "warn", "is_primary") == (100, 1010, 1901, 2, 1, 0, True, True)
assert pick("gpt-6-luna", "calls", "p50_ms", "p95_ms", "invalid_json", "warn") == (60, 610, 1141, 1, False)
assert pick("claude-haiku-5-5", "calls", "p50_ms", "p95_ms", "cost_per_1000_turns") == (40, 410, 761, None)
assert round(s["gemini-3.5-flash-lite"]["cost_per_1000_turns"], 4) == 1.2
assert round(s["gpt-6-luna"]["cost_per_1000_turns"], 4) == 0.5138          # tiền của lời gọi hỏng vẫn được tính

r = await call("GET", "/admin/llm/calls.csv", QT)
rows = list(csv.reader(io.StringIO(r.content.decode("utf-8"))))
assert rows[0] == "thoi_gian,mo_hinh,loai,do_tre_ms,token_vao,token_ra,chi_phi_usd,trang_thai".split(",")
assert len(rows) == 201 and all(len(x) == 8 and x[0].endswith("+07:00") for x in rows[1:])
assert abs(sum(float(x[6]) for x in rows[1:]) - 0.0929) < 1e-9
assert "mau" not in r.text and "@" not in r.text
```

- [ ] **Step 2: Chạy, thấy hỏng; Step 3: Viết API** bằng `percentile_cont` làm tròn tới mili giây, `count(*) FILTER (...)`; số liệu theo quy tắc ở spec; CSV bằng module `csv` của Python
- [ ] **Step 4: Viết test web:** mã mô hình lạ hiện nguyên mã; trạng thái `error` có nhãn chữ kèm biểu tượng (bản mẫu thiếu); `attempt` 2 hiện "Thành công (lần 2)"; chi phí `null` hiện "–"; chưa có lời gọi nào thì hiện câu rỗng; bấm Xuất CSV thì `saveFile` nhận đúng nội dung máy chủ trả
- [ ] **Step 5: Nối trang.** `modelById` gặp mã lạ thì trả tên bằng chính mã đó. Thêm `web` vào `pubspec.yaml` đúng bản đang có trong `pubspec.lock`. Xóa số liệu giả còn lại, giữ `ModelConfigPage` và phần trạng thái của nó cho PB-46, không đưa vào menu.
- [ ] **Step 6:** `flutter analyze`, `flutter test`, build web, tải CSV thật và mở bằng Excel; commit `PB-45: theo dõi AI và xuất CSV`

### Task 8: Đánh dấu góp ý sai (PB-47)

**Files:** Modify `backend/app/admin.py`, `backend/app/admin_stats.py`, `backend/tests/test_admin.py`, `lib/admin/admin_api.dart`, `lib/admin/admin_people_pages.dart`, `lib/admin/admin_overview_page.dart`, `test/admin_test.dart`

**Produces:** `PUT /admin/turns/{id}/flag` nhận `{"note": str}` (tối đa 500, được trống), `DELETE` cùng đường dẫn, đều 204; `flag: {note, by, at} | null` ở chi tiết phiên; `overview.flagged: [{session_id, user_name, scenario_title_vi, turns}]`, 5 phiên có lượt đánh dấu gần nhất; nhật ký `feedback.flag`, `feedback.unflag`

- [ ] **Step 1: Viết test**

```python
assert (await call("PUT", f"/admin/turns/{graded}/flag", QT, note="bắt lỗi câu đúng")).status_code == 204
r = (await call("GET", "/admin/sessions?flagged=true", QT)).json(); assert (r["total"], r["items"][0]["flagged"]) == (1, 1)
flag = (await turn(graded))["flag"]; assert (flag["note"], flag["by"]) == ("bắt lỗi câu đúng", "Quản Trị") and flag["at"]
assert [f["turns"] for f in (await call("GET", "/admin/overview", QT)).json()["flagged"]] == [1]
assert failed(await call("PUT", f"/admin/turns/{ungraded}/flag", QT, note=""), 404, "not_found")
assert (await call("DELETE", f"/admin/turns/{graded}/flag", QT)).status_code == 204
assert (await turn(graded))["flag"] is None and (await call("GET", "/admin/sessions?flagged=true", QT)).json()["total"] == 0
```

- [ ] **Step 2: Chạy, thấy hỏng; Step 3: Viết API** (đổi trên `feedback`, 0 dòng thì 404)
- [ ] **Step 4: Nối web:** nút đánh dấu kèm ô ghi chú, bỏ đánh dấu, bộ lọc, khối "Cần xem lại" ở Tổng quan bấm vào mở đúng phiên; lượt chưa chấm không có nút. Viết test web cho đánh dấu, bỏ đánh dấu và mở phiên từ Tổng quan.
- [ ] **Step 5:** các bộ kiểm tra đạt; bấm thử TC-ADM-13; commit `PB-47: đánh dấu góp ý sai`

### Task 9: Prompt theo phiên bản (PB-47)

**Files:** Modify `backend/app/prompts.py`, `backend/app/admin.py`, `backend/tests/test_admin.py`, `lib/admin/admin_api.dart`, `lib/admin/admin_content_pages.dart`, `lib/admin/admin_data.dart`, `test/admin_test.dart`

**Produces:**
- `prompts.py`: `def prompt_problem(kind: str, content: str) -> str | None`, câu tiếng Việt nêu chỗ sai, trống là dùng được
- `GET /admin/prompts` → `items: [{id, kind, version, content, note, is_active, created_at}]`, bản mới đứng trước; `POST /admin/prompts` nhận `{kind, content, note}` (201), nội dung trùng một phiên bản đã có cùng loại thì 409; `PUT /admin/prompts/{id}/active` (204)
- Nhật ký: `prompt.create` (chỉ ghi loại, số phiên bản, ghi chú), `prompt.activate` (số phiên bản trước và sau)

- [ ] **Step 1: Viết test**

```python
assert prompt_problem("roleplay", ROLEPLAY_SYSTEM) is None and prompt_problem("analysis", ANALYSIS_SYSTEM) is None
for bad, hint in ((ROLEPLAY_SYSTEM + "{abc}", "abc"), (ROLEPLAY_SYSTEM.replace("{ai_facts}", ""), "ai_facts"),
                  (ROLEPLAY_SYSTEM + "{level.__class__}", "level.__class__"), (ROLEPLAY_SYSTEM + "{level!r}", "level"),
                  (ROLEPLAY_SYSTEM + "{", "ngoặc"), (ROLEPLAY_SYSTEM + "{}", "ngoặc")):
    assert hint in prompt_problem("roleplay", bad), bad
assert "transcript" in prompt_problem("analysis", ANALYSIS_SYSTEM + "{transcript}")
assert prompt_problem("analysis", ANALYSIS_SYSTEM + '{"errors": []}') is None    # ví dụ JSON trong prompt là hợp lệ

moi = dict(kind="roleplay", content=ROLEPLAY_SYSTEM + "\n8. Be friendly.", note="Thân thiện hơn")
r = await call("POST", "/admin/prompts", QT, **moi)
assert r.status_code == 201 and (r.json()["version"], r.json()["is_active"]) == (2, False)
for content in (ROLEPLAY_SYSTEM, moi["content"]):                                  # chưa sửa gì, hoặc bấm Lưu hai lần
    assert failed(await call("POST", "/admin/prompts", QT, **moi | {"content": content}), 409, "unchanged")
assert failed(await call("POST", "/admin/prompts", QT, **moi | {"content": ROLEPLAY_SYSTEM + "{abc}"}), 422, "invalid_prompt")

old = await start(HV2, "hotel_checkin")
for target in (r.json()["id"], v1, r.json()["id"]):                                # đổi tới, đổi lui, đổi tới
    assert (await call("PUT", f"/admin/prompts/{target}/active", QT)).status_code == 204
    assert [x["id"] for x in await sql("SELECT id FROM prompt_versions WHERE kind = 'roleplay' AND is_active")] == [target]
assert await roleplay_prompt(old) == v1 and await roleplay_prompt(await start(HV2, "hotel_checkin")) == r.json()["id"]
```

- [ ] **Step 2: Chạy, thấy hỏng**
- [ ] **Step 3: Viết `prompt_problem`.** Đọc biến bằng `string.Formatter().parse`; tập biến cho phép lấy từ chính `ROLEPLAY_SYSTEM`, phải đủ và không thừa; có `!r` hoặc `:định_dạng` thì từ chối; `ValueError` là ngoặc nhọn lẻ. Prompt phân tích: từ chối mẫu `\{[a-z_]+\}`.
- [ ] **Step 4: Viết API.** Tạo bản mới: `LOCK TABLE prompt_versions IN SHARE ROW EXCLUSIVE MODE` rồi mới so trùng và lấy số lớn nhất cộng 1, nên bấm Lưu hai lần liền chỉ ra một bản. Đổi bản đang dùng bằng **hai** câu `UPDATE` trong một giao dịch, tắt trước bật sau: gộp một câu thì chỉ mục "một bản đang dùng" báo trùng tùy thứ tự dòng (đã thử).
- [ ] **Step 5: Nối trang Prompt,** xóa prompt giả. Ghi rõ dưới ô sửa: ba ví dụ mẫu của prompt phân tích nằm trong mã, bản nào cũng dùng chung. Test web: câu lỗi của máy chủ hiện dưới ô sửa và chữ còn nguyên; đổi bản đang dùng phải xác nhận.
- [ ] **Step 6:** các bộ kiểm tra đạt; bấm thử TC-ADM-18 kèm một lượt nói thật, đọc `llm_calls` thấy phiên bản 2; commit `PB-47: quản lý phiên bản prompt`

### Task 10: Tài liệu và kiểm tra cả đợt

**Files:** Modify `Docs/SRS_WeeSay.docx` (v0.11), `Docs/Ma_tran_truy_vet_WeeSay.xlsx`, `Docs/so_do/ve_uml.py` (SD-04, chạy lại), `AGENTS.md`, `PROGRESS.md`, `backend/README.md`

- [ ] SRS: FR-ADM-02 (30 phút, tối đa 12 giờ), FR-ADM-05 (ô thông tin AI được dùng), FR-ADM-08 (luôn xóa mềm), FR-ADM-09 (20 dòng), FR-ADM-21 (kỳ 30 ngày, cách tính chi phí), FR-ADM-23 (1%), FR-ADM-26 (5–15 giây, bỏ temperature), FR-ADM-31 (6 biến; prompt phân tích không có biến), NFR-02 (treo thì chuyển ngay, lỗi nhanh thử lại 2 lần), UC-A02, UC-A07, `system_settings`, API `/admin/settings`
- [ ] Ma trận: TC-ADM-17 (bỏ temperature, 5 và 15 giây), TC-ADM-18 (biến lạ bị từ chối), TC-NFR-02 (tách hai trường hợp treo và lỗi nhanh); ghi kết quả các ca đã chạy
- [ ] SD-04: thêm nhánh "hết thời gian chờ thì sang mô hình dự phòng"
- [ ] `AGENTS.md` mục `backend/` và `prototype/app/`: các tệp mới, cách chạy kiểm tra, web quản trị đã chạy dữ liệu thật
- [ ] Chạy lại từ đầu: `docker compose down -v` chỉ khi sinh viên đồng ý xóa CSDL dev; nếu không thì dùng CSDL đang có. Chạy mọi tệp trong `backend/tests/`, `flutter analyze`, `flutter test`, build web, bấm qua 6 trang; quay lại ứng dụng người học trên Pixel 7: đăng nhập và nói một lượt vẫn chạy
- [ ] Tự rà cả nhánh bằng `/code-review`, sửa lỗi tìm được; cập nhật `PROGRESS.md`; commit `PB-42..PB-45, PB-47: SRS v0.11 và ma trận truy vết`

## Để lại cho PB-41 và PB-46

- Hết 12 giây thì không thử lại, chuyển ngay sang mô hình dự phòng; lỗi trả về nhanh hoặc JSON sai thì thử lại tối đa 2 lần.
- Không gửi `temperature`, `top_p`, `top_k` cho mô hình nào. `llm.py` hiện đã không gửi; `experiments/pb21_prompt_v1/run.py` chỉ gửi khi gõ `--temperature`, nên số liệu ngày 14/12 đã đo ở mức mặc định.
- Claude không nhận `maxItems` trong JSON Schema ([nguồn](https://platform.claude.com/docs/en/build-with-claude/structured-outputs/schema-rules)), nên giới hạn 3 lỗi mỗi lượt phải do Pydantic giữ.
- Claude Haiku 5.5 và GPT-6 Luna mặc định có bước suy luận mức `medium`. Đo cả khi tắt trước khi chọn, vì lượt nói cần trả lời nhanh.
- Cần khóa API của OpenAI và Anthropic trong `.env`.
