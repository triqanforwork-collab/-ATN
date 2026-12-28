# Backend WeeSay

Máy chủ API viết bằng FastAPI, lưu dữ liệu trong PostgreSQL 16. Thiết kế nằm ở SRS mục 2.1 (kiến trúc), 5 (CSDL), 6.3 (API).

## Chạy

Mở Docker Desktop trước, rồi ở thư mục gốc của repo:

```powershell
docker compose up
```

Lần đầu mất vài phút, tùy mạng: tải Python và PostgreSQL, cài thư viện, tạo 15 bảng, nạp 15 tình huống và hai prompt. Các lần sau chỉ vài giây. Thấy dòng `Application startup complete.` là xong:

- http://127.0.0.1:8000/docs: trang liệt kê API và cho bấm thử.
- http://127.0.0.1:8000/health: hiện `{"status":"ok","tables":15}` là máy chủ và CSDL đều sẵn sàng.

Lưu một tệp trong `backend/app/` thì máy chủ tự nạp lại sau khoảng 2 giây. Dừng bằng Ctrl+C, dữ liệu trong CSDL vẫn còn cho lần sau.

Dùng `127.0.0.1`, đừng dùng `localhost`: trên Windows, `localhost` thử địa chỉ IPv6 trước nên mỗi lời gọi chậm thêm khoảng 0,2 giây.

Muốn luyện nói thì cần khóa của Groq và Gemini trong tệp `.env` ở thư mục gốc (chép từ `.env.example`). Chưa có khóa thì máy chủ vẫn bật, chỉ nhắc trong log. Sửa `.env` xong phải chạy lại `docker compose up`.

## Thử đăng nhập

Mở http://127.0.0.1:8000/docs:

1. `POST /api/v1/auth/register`, bấm **Try it out**, gửi `{"full_name": "Người thử", "identifier": "thu@example.com", "password": "123456", "age_confirmed": true}`. `age_confirmed` là lời tự xác nhận từ đủ 16 tuổi, hoặc cha mẹ, người giám hộ đã đồng ý; thiếu thì không tạo tài khoản. `identifier` là email hoặc số điện thoại dạng `+84987654321`.
2. Chép chuỗi `token` trong phần trả về, bấm **Authorize** ở đầu trang, dán vào rồi bấm **Authorize**. Từ đây mọi lời gọi trong trang này là của tài khoản đó.
3. `PUT /api/v1/me/survey` để lưu khảo sát đầu vào, ví dụ `{"level": "B1", "goal": "work", "field": null, "minutes_per_day": 15, "self_weaknesses": ["tense"]}`. Gửi lại thì ghi đè.
4. `PUT /api/v1/me/consent` để đồng ý xử lý dữ liệu. Chưa đồng ý thì chưa luyện nói được.

Quên mật khẩu bằng số điện thoại thì mã hiện trong log (`SMS giả lập tới số có đuôi …`), vì SMS thật chưa nối. Bằng email thì thư được gửi thật từ Gmail của WeeSay, cần `SMTP_USER` và `SMTP_PASSWORD` trong `.env`.

## Thử một lượt nói

Đăng nhập và đồng ý xử lý dữ liệu như mục trên trước.

1. Chuẩn bị một bản ghi tiếng Anh dưới 60 giây, đuôi `m4a`, `wav` hoặc `webm`: ghi bằng điện thoại rồi chép sang máy, hoặc tạo bằng giọng máy. Đoạn PowerShell sau tạo `thu.wav` trong thư mục Downloads:

   ```powershell
   Add-Type -AssemblyName System.Speech
   $giong = New-Object System.Speech.Synthesis.SpeechSynthesizer
   $giong.SelectVoiceByHints("NotSet", "NotSet", 0, "en-US")
   $giong.SetOutputToWaveFile("$HOME\Downloads\thu.wav")
   $giong.Speak("Yes, I have reservation for two people at seven.")
   $giong.Dispose()
   ```

2. Mở http://127.0.0.1:8000/docs, bấm vào `POST /api/v1/sessions`, bấm **Try it out**, thay nội dung bằng `{"scenario_id": "restaurant_order", "mode": "practice"}` rồi bấm **Execute**. Nhớ số `session_id` trong phần trả về.
3. Bấm vào `POST /api/v1/sessions/{session_id}/turns`, bấm **Try it out**, điền `session_id`, chọn tệp ở ô `audio`, để `turn_no` là 1 rồi bấm **Execute**. Khoảng 2 giây sau có câu đã nhận dạng và lời đáp của AI. Nói câu tiếp theo thì tăng `turn_no` thêm 1.
4. Bấm vào `GET /api/v1/turns/{turn_id}/feedback`, điền `turn_id` vừa nhận. Mã 202 là đang chấm, chờ một giây rồi bấm lại; mã 200 kèm góp ý.
5. Bước 3 hoặc 4 báo `llm_unavailable` là AI hỏng, câu nói vẫn được giữ (bước 3 báo kèm `turn_id` và câu đã nhận dạng để ứng dụng hiện lại). Bấm vào `POST /api/v1/turns/{turn_id}/retry`, điền `turn_id` để gọi lại phần còn thiếu, không phải ghi âm lại. Góp ý thì lấy như bước 4.
6. Nói xong vài câu thì bấm vào `POST /api/v1/sessions/{session_id}/end` để kết thúc và xem tổng kết. Phiên đã kết thúc không nhận thêm câu nói; `GET /api/v1/sessions` liệt kê các phiên đã kết thúc.

Bản ghi được gửi tới Groq, câu nói được gửi tới Google. Khóa miễn phí thì chỉ nói nội dung thử, đừng nói thông tin riêng của mình hay của người khác.

## Chạy ứng dụng với máy chủ này

Máy ảo Android: chạy `flutter run` trong `prototype/app/` là đủ, ứng dụng tự gọi `http://10.0.2.2:8000` (địa chỉ của máy tính nhìn từ máy ảo).

Điện thoại thật: máy chủ dev chỉ nhận kết nối từ chính máy tính, nên cắm cáp USB, bật gỡ lỗi USB, rồi cho điện thoại mượn cổng 8000 của máy tính. Rút cáp thì chạy lại lệnh đầu.

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -d reverse tcp:8000 tcp:8000
```

```powershell
flutter run --dart-define=API_URL=http://127.0.0.1:8000
```

## Chạy trên iPhone

Xcode chỉ chạy trên macOS, nên GitHub build hộ (`.github/workflows/ios.yml`), còn cài thì làm trên Windows. iPhone không mượn cổng qua cáp USB như Android được, nên phải gọi máy chủ qua Wi-Fi.

1. Thêm dòng `API_BIND=0.0.0.0` vào `.env`, chạy lại `docker compose up`. Từ lúc này mọi máy cùng mạng Wi-Fi gọi được máy chủ dev, nên chỉ bật ở mạng tin được, thử xong thì xóa dòng này rồi chạy lại.
2. Lấy địa chỉ của máy tính trong mạng Wi-Fi:

   ```powershell
   (Get-NetIPConfiguration | Where-Object IPv4DefaultGateway).IPv4Address.IPAddress
   ```

3. Mở Safari trên iPhone, vào `http://<địa chỉ đó>:8000/health`. Chưa thấy `"status":"ok"` thì hai máy khác mạng, hoặc tường lửa Windows đang chặn Docker; ứng dụng cũng sẽ không gọi được. Laptop phải dùng Wi-Fi chung, không dùng mạng chia sẻ từ chính iPhone đó.
4. Trên GitHub: **Actions** → **Build iOS** → **Run workflow**, điền `http://<địa chỉ đó>:8000`, để loại máy Mac là `macos-26-intel`. Chờ khoảng 15 phút không có máy trống thì GitHub tự hủy ("The job was not acquired by Runner"): bấm **Run workflow** lại và chọn loại kia, đừng bấm Re-run vì nó giữ loại cũ. Chạy xong thì tải `WeeSay.ipa` ở mục **Artifacts** (phải đăng nhập GitHub). Địa chỉ nằm cứng trong tệp, đổi mạng Wi-Fi thì build lại.
5. Cài iTunes và iCloud bản tải từ web của Apple (bản Microsoft Store không dùng được, liên kết ở trang Sideloadly), rồi [Sideloadly](https://sideloadly.io). Khởi động lại máy, cắm iPhone, bấm **Tin cậy** trên điện thoại, kéo `WeeSay.ipa` vào rồi đăng nhập Apple ID để ký. Đây là công cụ của bên thứ ba, nên dùng Apple ID phụ.
6. Trên iPhone: **Cài đặt** → **Cài đặt chung** → **VPN & Quản lý thiết bị**, tin cậy Apple ID vừa dùng; rồi **Quyền riêng tư & Bảo mật** → **Chế độ nhà phát triển**, bật lên và khởi động lại máy. Mục này chỉ hiện sau khi đã cài một ứng dụng kiểu này.
7. Mở ứng dụng, cho phép truy cập mạng cục bộ khi iPhone hỏi. Lần gọi đầu có thể báo lỗi vì gửi đi trước khi bấm cho phép, thử lại là được.

Safari vào được `/health` mà ứng dụng vẫn báo không kết nối được máy chủ: iPhone đang chặn quyền mạng cục bộ của ứng dụng (Safari không cần quyền này). Xóa ứng dụng rồi cài lại để iPhone hỏi lại từ đầu, bật công tắc trong Cài đặt có thể không đủ. Quyền này cần dòng `NSLocalNetworkUsageDescription` trong `prototype/app/ios/Runner/Info.plist`, đừng xóa dòng đó.

Apple ID miễn phí thì ứng dụng chạy được 7 ngày, hết hạn thì làm lại bước 5. Nút đăng nhập Google chưa có trên iOS, dùng email hoặc số điện thoại.

## Web quản trị

Tạo quản trị viên: đăng ký một tài khoản bằng email như mục "Thử đăng nhập", rồi nâng quyền bằng lệnh dưới (thay email). Quản trị viên không tạo được từ giao diện.

```powershell
docker compose exec db psql -U weesay -c "UPDATE users SET role = 'admin' WHERE email = 'thu@example.com'"
```

Đăng nhập ở `POST /api/v1/admin/login`, dùng `token` trả về như mục "Thử đăng nhập". Token của ứng dụng người học không gọi được API quản trị, kể cả khi tài khoản là quản trị viên. Để yên 30 phút hoặc quá 12 giờ thì phải đăng nhập lại; dùng ứng dụng người học bằng chính tài khoản đó không tính là đang thao tác trên web quản trị.

Xem trên trình duyệt: ở `prototype/app/` chạy `flutter build web -t lib/main_admin.dart -o build/admin_web`, rồi mở bằng cấu hình `weesay-admin-web` (cổng 8766).

Dữ liệu mẫu để các trang có số mà xem (32 người học, 41 phiên, 205 lời gọi AI). Gỡ ra không đụng tới tài khoản thật:

```powershell
docker compose exec backend python tests/sample_data.py
docker compose exec backend python tests/sample_data.py --xoa
```

## Lệnh hay dùng

| Việc | Lệnh |
|---|---|
| Kiểm tra khung API (khi máy chủ đang chạy) | `docker compose exec backend python tests/test_api.py` |
| Kiểm tra đăng ký, đăng nhập, quên mật khẩu, khảo sát, không gửi thư thật | `docker compose exec backend python tests/test_account.py` |
| Kiểm tra kết quả chấm, từ mục tiêu, độ trôi chảy (không cần Docker) | `python backend/tests/test_analysis.py` |
| Kiểm tra tình huống, lượt nói và tổng kết, dùng AI giả nên không tốn lượt gọi | `docker compose exec backend python tests/test_conversation.py` |
| Kiểm tra API của web quản trị trên dữ liệu mẫu | `docker compose exec backend python tests/test_admin.py` |
| Gõ SQL thẳng vào CSDL (`\dt` xem các bảng, `\q` thoát) | `docker compose exec db psql -U weesay` |
| Chạy lại sau khi đổi `requirements.txt` | `docker compose up --build` |
| Xem các lượt đã lưu | `docker compose exec db psql -U weesay -c "SELECT id, transcript, words_per_minute, long_pauses, ai_reply FROM turns"` |
| Xem các lần gọi LLM: kết quả, độ trễ, token, chi phí | `docker compose exec db psql -U weesay -c "SELECT turn_id, kind, attempt, status, latency_ms, tokens_in, tokens_out, cost_usd FROM llm_calls ORDER BY id"` |
| Xóa CSDL dev để tạo lại từ đầu | `docker compose down -v` |

Phải tạo lại CSDL dev khi đổi `schema.sql`, `app/prompts.py` hoặc `seed/scenarios.json`. PostgreSQL chỉ chạy `schema.sql` khi CSDL còn trống; tình huống và prompt đã nạp thì máy chủ không nạp đè, vì đó có thể là bản quản trị viên đã sửa.

`docker compose down -v` xóa sạch dữ liệu và bản ghi âm. Chỉ dùng trên máy dev, không bao giờ chạy trên máy chủ thật.

## Một lời gọi đi qua những đâu

Lấy `GET /health` làm ví dụ:

1. Trình duyệt gọi cổng 8000 của máy. Docker chuyển vào container `backend`, Uvicorn nhận rồi đưa cho FastAPI.
2. FastAPI thấy hàm `health` cần `db: Db` nên chạy `connection()` trong `db.py` trước để mượn một kết nối CSDL. Đây chính là `Depends` ở mục 5 của tài liệu tự học.
3. `health` đếm số bảng trong CSDL và so với `schema.sql`.
4. Hàm chạy xong thì thay đổi được lưu (commit), kết nối trả lại cho lời gọi khác, rồi FastAPI mới gửi JSON về.
5. Có lỗi ở bất kỳ bước nào thì mọi thay đổi bị hủy, `errors.py` đổi lỗi thành `{"code": "...", "message_vi": "..."}` như SRS quy ước.

## Một lượt nói đi qua những đâu

1. `send_turn` trong `conversation.py` nhận bản ghi, kiểm tra đuôi và dung lượng, rồi giao cho `take_turn`. Ứng dụng gửi lại một lượt đang xử lý thì chờ chung kết quả, không tạo lượt thứ hai.
2. `take_turn` đọc phiên và các lượt trước trong CSDL.
3. `stt.py` gửi bản ghi cho Whisper, nhận về câu nói và mốc thời gian từng từ. Không nghe thấy lời nói thì báo `no_speech` và không lưu gì.
4. `fluency` trong `analysis.py` tính tốc độ nói và số lần ngừng dài từ các mốc thời gian đó. Lượt được lưu vào bảng `turns`, bản ghi vào `/data/audio`. Từ đây AI có hỏng thì câu nói vẫn còn.
5. `llm.py` gọi Gemini hai lần cùng lúc: nhập vai (`reply`) và phân tích (`analyze`). Lời gọi hỏng thì thử lại tối đa 2 lần, lần nào cũng ghi một dòng vào `llm_calls`. Có lời đáp là trả ngay cho ứng dụng.
6. Phân tích xong thì `grade` lưu vào `feedback`, `errors`, `vocab_usage`. Ứng dụng hỏi `GET /turns/{turn_id}/feedback` mỗi giây để lấy.
7. Thử lại vẫn hỏng thì báo 503. Ứng dụng gọi `POST /turns/{turn_id}/retry`: `take_missing` đọc lại lượt trong CSDL và chỉ gọi phần còn thiếu.

## Điểm tổng kết tính thế nào

`end_session` trong `summary.py` chờ các lượt cuối chấm xong, đọc góp ý của mọi lượt rồi đưa cho `summarize` tính. Không gọi AI, nên mở phiên ra cộng tay từ các lượt là được đúng số trên màn hình. Lượt nào AI không chấm được thì không tính vào điểm.

| Tiêu chí | Điểm của một lượt | Điểm của phiên |
|---|---|---|
| Ngữ pháp | 100, mỗi lỗi trừ 25 | Trung bình các lượt |
| Mức độ phù hợp | Đúng ngữ cảnh 100, đúng một phần 50, lạc đề 0 | Trung bình các lượt |
| Từ vựng mục tiêu | Không tính theo lượt | Số từ mục tiêu đã dùng trong phiên ÷ tổng số từ mục tiêu × 100 |
| Độ trôi chảy | Số từ/phút, tối đa 100, mỗi lần ngừng dài trừ 10 | Trung bình các lượt từ 5 từ trở lên |

Điểm chung là trung bình của các tiêu chí có điểm. Phần lẻ từ 0,5 thì làm tròn lên. Ví dụ phiên có ba lượt với 1, 0, 1 lỗi: ngữ pháp = (75 + 100 + 75) ÷ 3 = 83,3 → 83. Cách quy đổi này đang chờ sinh viên chốt; muốn đổi thì sửa bốn hằng số ở đầu `summary.py`, phiên cũ giữ điểm đã lưu.

## Từng tệp làm gì

| Tệp | Việc |
|---|---|
| `compose.yaml` (thư mục gốc) | Khai báo hai container `backend` và `db`, chờ `db` sẵn sàng mới bật `backend` |
| `Dockerfile` | Cách tạo image của backend: Python, thư viện, mã nguồn |
| `.dockerignore` | Những thứ không được vào image, quan trọng nhất là `.env` chứa khóa API |
| `app/main.py` | Tạo ứng dụng, mở và đóng kết nối, API `/health` |
| `app/scenarios.py` | Danh sách và chi tiết tình huống (PB-30) |
| `app/conversation.py` | Bắt đầu phiên, gửi lượt nói, lấy góp ý (PB-26), gửi lại lượt hỏng (PB-27) |
| `app/summary.py` | Kết thúc phiên, tổng kết, lịch sử (PB-33, PB-34) |
| `app/stt.py` | Nhận dạng giọng nói bằng Whisper qua Groq |
| `app/llm.py` | Lớp trung gian LLM: `reply()` nhập vai, `analyze()` phân tích; thử lại, ghi `llm_calls`, bảng giá mô hình (PB-27) |
| `app/prompts.py` | Nội dung hai prompt (PB-21) |
| `app/auth.py` | Ai đang gọi API: phát hành và kiểm tra JWT |
| `app/account.py` | Đăng ký, đăng nhập, Google, quên mật khẩu, đăng xuất, đồng ý xử lý dữ liệu (PB-25), khảo sát đầu vào (PB-29) |
| `app/seed.py` | Nạp 15 tình huống và hai prompt vào CSDL lúc máy chủ bật |
| `app/db.py` | Nhóm kết nối CSDL và `Db`, thứ mọi API dùng để truy vấn |
| `app/errors.py` | `ApiError` và chỗ đổi mọi lỗi về cùng một dạng |
| `app/analysis.py` | Kiểu dữ liệu kết quả chấm mà LLM phải trả về (PB-19); phần máy chủ tự tính: từ mục tiêu đã dùng, độ trôi chảy (PB-28) |
| `db/schema.sql` | Nguồn duy nhất của 15 bảng (PB-18) |
| `seed/` | 15 tình huống (`scenarios.json`, sinh từ `Docs/Tinh_huong_15.md`) và nội dung ôn tập (các tệp CSV) |
| `import_learning.py` | Kiểm tra và nạp nội dung ôn tập (PB-68) |

## Thêm một API

Mỗi nhóm nghiệp vụ trong sơ đồ thành phần (tài khoản, tình huống, hội thoại, tổng kết và gợi ý, ôn tập, quản trị) là một tệp trong `app/`, tạo khi làm tới. Ví dụ ngắn nhất là `scenarios.py`; `conversation.py` là ví dụ đầy đủ. Mẫu:

```python
from fastapi import APIRouter

from app.auth import CurrentUser
from app.db import Db
from app.errors import ApiError

router = APIRouter(prefix="/api/v1")


@router.get("/scenarios/{scenario_id}", response_model=ScenarioDetail)
async def get_scenario(scenario_id: str, user: CurrentUser, db: Db):
    result = await db.execute("SELECT * FROM scenarios WHERE id = %s AND status = 'visible'", [scenario_id])
    scenario = await result.fetchone()
    if scenario is None:
        raise ApiError(404, "not_found", "Không tìm thấy tình huống này.")
    return scenario
```

`response_model` là danh sách trường được phép gửi đi: cột nào không khai báo trong `ScenarioDetail` thì FastAPI bỏ, dù câu SQL có lấy ra. Viết xong thì gắn vào `main.py` bằng `app.include_router(router)`. Thiếu `user: CurrentUser` thì người chưa đăng nhập cũng gọi được. Truy vấn dữ liệu của người học thì luôn lọc theo `user["id"]`.

## Học cùng tài liệu PB-10

Bài tập trong `Docs/Tu_hoc_FastAPI_PB10.docx` nằm ở `backend/main.py`, không đụng tới `backend/app/main.py`. Hai bên cùng dùng cổng 8000, nên khi máy chủ thật đang chạy thì chạy bài tập ở cổng khác: `fastapi dev main.py --port 8001`.

Mục 9 của tài liệu vẽ nhiều thư mục con (`routers/`, `schemas/`, `services/`). Bản thật gọn hơn: mỗi nhóm nghiệp vụ một tệp trong `app/`.

## Vì sao làm vậy

**Vì sao viết SQL thẳng mà không dùng ORM?** Các bảng đã có một nguồn duy nhất là `schema.sql`; ERD và từ điển dữ liệu cũng sinh từ đó. Dùng ORM thì phải khai báo lại 15 bảng bằng Python, hai nơi dễ lệch nhau.

**Viết SQL thẳng có bị chèn mã SQL (SQL injection) không?** Không, miễn là giá trị luôn truyền riêng qua `%s` như mẫu trên. Không bao giờ ghép giá trị vào câu SQL bằng f-string hay dấu cộng.

**Nhóm kết nối (pool) để làm gì?** Mở kết nối tới PostgreSQL tốn thời gian, nên giữ lại dùng tiếp: lúc rảnh giữ 1, lúc đông tăng tới 10.

**Vì sao các hàm là `async`?** Một lượt nói phải chờ Whisper rồi chờ hai lời gọi LLM. Trong lúc chờ, máy chủ vẫn phục vụ được người khác (mục 6 của tài liệu tự học).

**Vì sao trả lời đáp trước, góp ý sau?** Người học cần lời đáp để nói tiếp, còn góp ý tới chậm một, hai giây cũng được. Hai lời gọi chạy song song nên không cái nào phải chờ cái kia.

**Vì sao không giữ kết nối CSDL trong lúc chờ AI?** Chỉ có tối đa 10 kết nối. Giữ suốt một lượt thì người thứ 11 nói cùng lúc phải đợi, dù CSDL đang rảnh.

**Vì sao máy chủ tự tìm từ mục tiêu trong câu mà không hỏi LLM?** Lúc chạy thử prompt, 5 trên 57 câu bị LLM kể ra từ không hề có trong câu.

**Tốc độ nói và ngừng dài tính thế nào?** Tốc độ là số từ chia cho thời gian từ lúc bắt đầu từ đầu tiên tới lúc hết từ cuối, gồm cả lúc ngừng ở giữa. Ví dụ 9 từ trong 4,7 giây là 115 từ/phút. Khoảng trống từ 1 giây trở lên giữa hai từ là một lần ngừng dài. Câu dưới 5 từ thì không đo tốc độ, nên góp ý để trống cả phần trôi chảy.

**Sao không đặt ngưỡng ngừng dài thấp hơn 1 giây?** Whisper bỏ mất các khoảng lặng ngắn: thử bằng giọng máy thì khoảng 0,25 và 0,44 giây biến mất, khoảng 0,97 giây chỉ còn 0,84. Ngưỡng dưới 0,5 giây là đếm theo sai số của Whisper chứ không phải theo người nói.

**Vì sao một lượt chỉ có 28 giây cho mọi lời gọi AI?** Ứng dụng chờ tối đa 30 giây. Mỗi lời gọi được 12 giây, nên gọi ba lần mà lần nào cũng treo là 36 giây: người học đã bỏ đi mà máy chủ vẫn gọi và vẫn tốn tiền. Vì vậy hết giờ của lượt thì thôi, dù chưa thử đủ ba lần; 2 giây còn lại để dành cho đường truyền.

**Vì sao JSON sai cũng ghi chi phí?** Google tính tiền theo token đã sinh ra, không cần biết mình có dùng được không. Bỏ qua các lần này thì chi phí trên 1.000 lượt ở chương 4 thấp hơn thật.

**Vì sao phải lưu xong mới trả lời?** Trả lời trước rồi mới lưu thì lúc lưu hỏng, ứng dụng vẫn tưởng là thành công. `scope="function"` trong `db.py` bắt FastAPI làm đúng thứ tự, và `tests/test_api.py` có kiểm tra điều này.

**Vì sao ứng dụng chỉ nhận thông báo lỗi chung chung?** Chi tiết lỗi có thể lộ cấu trúc hệ thống hoặc dữ liệu của người khác, nên chỉ ghi trong log của máy chủ, tức cửa sổ đang chạy `docker compose up`. Log cũng không được có câu nói của người học và khóa API, nên lỗi của thư viện HTTP và PostgreSQL chỉ ghi tên lỗi.

**Mật khẩu CSDL nằm ngay trong `compose.yaml` có sao không?** Đây là mật khẩu của máy dev: cổng CSDL không mở ra ngoài và chưa có dữ liệu thật. Máy chủ thật (PB-35) sẽ đọc mật khẩu từ `.env`.

**JWT là gì?** Một chuỗi ghi mã tài khoản và hạn dùng, kèm chữ ký tạo từ `JWT_SECRET`. Ai cũng đọc được nội dung nhưng sửa một chữ là chữ ký sai, nên máy chủ tin được mà không phải lưu danh sách phiên.

**JWT còn hạn thì làm sao đăng xuất được?** Trong JWT có số `ver`, bằng `token_version` của tài khoản lúc đăng nhập. Đăng xuất hoặc đổi mật khẩu tăng số này trong CSDL, mọi JWT cũ lệch số nên bị từ chối.

**Vì sao băm mật khẩu bằng argon2 mà không phải SHA-256?** SHA-256 quá nhanh: có CSDL trong tay thì thử được hàng tỉ mật khẩu mỗi giây. Argon2 cố ý chậm và tốn bộ nhớ.

**Vì sao khảo sát nằm ngay trong bảng `users`?** Mỗi người chỉ có một bản khảo sát đang dùng, làm lại là thay bản cũ. Bảng riêng chỉ cần khi muốn giữ lịch sử các lần làm.

**Khảo sát gửi lên sai kiểu thì ai chặn?** Lớp `Survey` trong `account.py`: `Literal` liệt kê đúng những giá trị được nhận, nên trình độ C1 hay 7 phút mỗi ngày bị FastAPI trả 422 trước khi hàm của mình chạy. CSDL còn một lớp chặn nữa bằng `CHECK`.

**Vì sao sai mật khẩu và không có tài khoản báo giống nhau?** Báo khác nhau thì ai cũng dò được email nào đang dùng WeeSay.

## Khi gặp lỗi

| Trên màn hình | Nguyên nhân | Cách xử lý |
|---|---|---|
| `failed to connect to the docker API` | Docker Desktop chưa mở | Mở Docker Desktop, chờ nó chạy xong rồi thử lại |
| `port is already allocated` hoặc `Only one usage of each socket address` | Chương trình khác đang dùng cổng 8000, thường là bài tập PB-10 chạy bằng `fastapi dev` | Tắt chương trình đó rồi chạy lại, hoặc chạy bài tập ở cổng 8001 |
| `container weesay-db-1 exited (3)` | `schema.sql` sai cú pháp, dòng `ERROR` phía trên ghi rõ dòng số mấy | Sửa tệp, chạy `docker compose down -v`, rồi `docker compose up` |
| `/health` báo `db_outdated` | Số bảng trong CSDL khác `schema.sql` | Trên máy dev: `docker compose down -v`, rồi `docker compose up` |
| API báo `db_unavailable` | Thường là container `db` đang tắt; nguyên nhân nằm ở dòng `Lỗi CSDL` trong log | Chạy lại `docker compose up` |
| API báo `internal_error` | Lỗi trong mã của mình | Đọc dòng cuối của đoạn `Traceback` trong log |
| `ModuleNotFoundError` hoặc `Form data requires "python-multipart"` | `requirements.txt` có thư viện mới, image còn bản cũ | `docker compose up --build` |
| `Thiếu GROQ_API_KEY trong tệp .env` | Chưa có tệp `.env` hoặc chưa điền khóa | Chép `.env.example` thành `.env`, điền khóa, chạy lại `docker compose up` |
| API báo `stt_unavailable` (Whisper) hoặc `llm_unavailable` (Gemini) | Xem dòng `ERROR` trong log: `HTTP 401` hoặc `API key not valid` là khóa sai; `LocalProtocolError` là khóa trống hoặc thừa dấu cách; `HTTP 429` là hết lượt miễn phí; `ConnectError`, `ReadTimeout` là mạng | Sửa khóa trong `.env` rồi chạy lại `docker compose up`, hoặc chờ một phút rồi gửi lại |
| Log nhắc `Chưa có giá của …` | `GEMINI_MODEL` trong `.env` là mô hình chưa có trong `PRICES` của `app/llm.py`, nên `llm_calls` ghi chi phí 0 | Thêm giá của mô hình đó, lấy ở https://ai.google.dev/pricing |
| API báo `unauthorized` | Chưa bấm **Authorize**, đã đăng xuất, vừa đổi mật khẩu, hoặc `JWT_SECRET` đã đổi | Đăng nhập lại |
| Không thấy thư chứa mã OTP | Địa chỉ đó chưa có tài khoản, thư nằm trong mục Spam, hoặc log có dòng `Không gửi được email OTP`: `SMTPAuthenticationError` là sai mật khẩu ứng dụng | Tạo lại mật khẩu ứng dụng, sửa `.env` rồi chạy lại `docker compose up` |
| API báo `no_speech` | Bản ghi im lặng, chỉ có tiếng ồn hoặc ngắn dưới nửa giây | Ghi lại, nói gần micro hơn |
| Sửa prompt hoặc tình huống mà AI vẫn theo bản cũ | CSDL đang giữ bản đã nạp | Trên máy dev: `docker compose down -v`, rồi `docker compose up` |
