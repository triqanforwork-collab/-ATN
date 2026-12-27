# Backend WeeSay

Máy chủ API viết bằng FastAPI, lưu dữ liệu trong PostgreSQL 16. Thiết kế nằm ở SRS mục 2.1 (kiến trúc), 5 (CSDL), 6.3 (API).

## Chạy

Mở Docker Desktop trước, rồi ở thư mục gốc của repo:

```powershell
docker compose up
```

Lần đầu mất vài phút, tùy mạng: tải Python và PostgreSQL, cài thư viện, tạo 15 bảng. Các lần sau chỉ vài giây. Thấy dòng `Application startup complete.` là xong:

- http://127.0.0.1:8000/docs: trang liệt kê API và cho bấm thử.
- http://127.0.0.1:8000/health: hiện `{"status":"ok","tables":15}` là máy chủ và CSDL đều sẵn sàng.

Lưu một tệp trong `backend/app/` thì máy chủ tự nạp lại sau khoảng 2 giây. Dừng bằng Ctrl+C, dữ liệu trong CSDL vẫn còn cho lần sau.

Dùng `127.0.0.1`, đừng dùng `localhost`: trên Windows, `localhost` thử địa chỉ IPv6 trước nên mỗi lời gọi chậm thêm khoảng 0,2 giây.

## Lệnh hay dùng

| Việc | Lệnh |
|---|---|
| Kiểm tra API (khi máy chủ đang chạy) | `docker compose exec backend python tests/test_api.py` |
| Gõ SQL thẳng vào CSDL (`\dt` xem các bảng, `\q` thoát) | `docker compose exec db psql -U weesay` |
| Chạy lại sau khi đổi `requirements.txt` | `docker compose up --build` |
| Xóa CSDL dev để tạo lại từ `schema.sql` | `docker compose down -v` |

Đổi `schema.sql` thì luôn phải tạo lại CSDL dev: PostgreSQL chỉ chạy tệp này khi CSDL còn trống.

`docker compose down -v` xóa sạch dữ liệu. Chỉ dùng trên máy dev, không bao giờ chạy trên máy chủ thật.

## Một lời gọi đi qua những đâu

Lấy `GET /health` làm ví dụ:

1. Trình duyệt gọi cổng 8000 của máy. Docker chuyển vào container `backend`, Uvicorn nhận rồi đưa cho FastAPI.
2. FastAPI thấy hàm `health` cần `db: Db` nên chạy `connection()` trong `db.py` trước để mượn một kết nối CSDL. Đây chính là `Depends` ở mục 5 của tài liệu tự học.
3. `health` đếm số bảng trong CSDL và so với `schema.sql`.
4. Hàm chạy xong thì thay đổi được lưu (commit), kết nối trả lại cho lời gọi khác, rồi FastAPI mới gửi JSON về.
5. Có lỗi ở bất kỳ bước nào thì mọi thay đổi bị hủy, `errors.py` đổi lỗi thành `{"code": "...", "message_vi": "..."}` như SRS quy ước.

## Từng tệp làm gì

| Tệp | Việc |
|---|---|
| `compose.yaml` (thư mục gốc) | Khai báo hai container `backend` và `db`, chờ `db` sẵn sàng mới bật `backend` |
| `Dockerfile` | Cách tạo image của backend: Python, thư viện, mã nguồn |
| `.dockerignore` | Những thứ không được vào image, quan trọng nhất là `.env` chứa khóa API |
| `app/main.py` | Tạo ứng dụng, mở và đóng kết nối CSDL, API `/health` |
| `app/db.py` | Nhóm kết nối CSDL và `Db`, thứ mọi API dùng để truy vấn |
| `app/errors.py` | `ApiError` và chỗ đổi mọi lỗi về cùng một dạng |
| `app/analysis.py` | Kiểu dữ liệu kết quả chấm mà LLM phải trả về (PB-19) |
| `db/schema.sql` | Nguồn duy nhất của 15 bảng (PB-18) |
| `import_learning.py`, `seed/` | Kiểm tra và nạp nội dung ôn tập (PB-68) |

## Thêm một API

Mỗi nhóm nghiệp vụ trong sơ đồ thành phần (tài khoản, hội thoại, tổng kết và gợi ý, ôn tập, quản trị) là một tệp trong `app/`, tạo khi làm tới. Mẫu:

```python
from fastapi import APIRouter

from app.db import Db
from app.errors import ApiError

router = APIRouter(prefix="/api/v1")


@router.get("/scenarios/{scenario_id}")
async def get_scenario(scenario_id: str, db: Db):
    result = await db.execute("SELECT id, title_vi, level FROM scenarios WHERE id = %s", [scenario_id])
    scenario = await result.fetchone()
    if scenario is None:
        raise ApiError(404, "not_found", "Không tìm thấy tình huống này.")
    return scenario
```

rồi gắn vào `main.py` bằng `app.include_router(router)`.

## Học cùng tài liệu PB-10

Bài tập trong `Docs/Tu_hoc_FastAPI_PB10.docx` nằm ở `backend/main.py`, không đụng tới `backend/app/main.py`. Hai bên cùng dùng cổng 8000, nên khi máy chủ thật đang chạy thì chạy bài tập ở cổng khác: `fastapi dev main.py --port 8001`.

Mục 9 của tài liệu vẽ nhiều thư mục con (`routers/`, `schemas/`, `services/`). Bản thật gọn hơn: mỗi nhóm nghiệp vụ một tệp trong `app/`.

## Vì sao làm vậy

**Vì sao viết SQL thẳng mà không dùng ORM?** Các bảng đã có một nguồn duy nhất là `schema.sql`; ERD và từ điển dữ liệu cũng sinh từ đó. Dùng ORM thì phải khai báo lại 15 bảng bằng Python, hai nơi dễ lệch nhau.

**Viết SQL thẳng có bị chèn mã SQL (SQL injection) không?** Không, miễn là giá trị luôn truyền riêng qua `%s` như mẫu trên. Không bao giờ ghép giá trị vào câu SQL bằng f-string hay dấu cộng.

**Nhóm kết nối (pool) để làm gì?** Mở kết nối tới PostgreSQL tốn thời gian, nên giữ lại dùng tiếp: lúc rảnh giữ 1, lúc đông tăng tới 10.

**Vì sao các hàm là `async`?** Một lượt nói phải chờ Whisper rồi chờ hai lời gọi LLM. Trong lúc chờ, máy chủ vẫn phục vụ được người khác (mục 6 của tài liệu tự học).

**Vì sao phải lưu xong mới trả lời?** Trả lời trước rồi mới lưu thì lúc lưu hỏng, ứng dụng vẫn tưởng là thành công. `scope="function"` trong `db.py` bắt FastAPI làm đúng thứ tự, và `tests/test_api.py` có kiểm tra điều này.

**Vì sao ứng dụng chỉ nhận thông báo lỗi chung chung?** Chi tiết lỗi có thể lộ cấu trúc hệ thống hoặc dữ liệu của người khác, nên chỉ ghi trong log của máy chủ, tức cửa sổ đang chạy `docker compose up`.

**Mật khẩu CSDL nằm ngay trong `compose.yaml` có sao không?** Đây là mật khẩu của máy dev: cổng CSDL không mở ra ngoài và chưa có dữ liệu thật. Máy chủ thật (PB-35) sẽ đọc mật khẩu từ `.env`.

## Khi gặp lỗi

| Trên màn hình | Nguyên nhân | Cách xử lý |
|---|---|---|
| `failed to connect to the docker API` | Docker Desktop chưa mở | Mở Docker Desktop, chờ nó chạy xong rồi thử lại |
| `port is already allocated` hoặc `Only one usage of each socket address` | Chương trình khác đang dùng cổng 8000, thường là bài tập PB-10 chạy bằng `fastapi dev` | Tắt chương trình đó rồi chạy lại, hoặc chạy bài tập ở cổng 8001 |
| `container weesay-db-1 exited (3)` | `schema.sql` sai cú pháp, dòng `ERROR` phía trên ghi rõ dòng số mấy | Sửa tệp, chạy `docker compose down -v`, rồi `docker compose up` |
| `/health` báo `db_outdated` | Số bảng trong CSDL khác `schema.sql` | Trên máy dev: `docker compose down -v`, rồi `docker compose up` |
| API báo `db_unavailable` | Thường là container `db` đang tắt; nguyên nhân nằm ở dòng `Lỗi CSDL` trong log | Chạy lại `docker compose up` |
| API báo `internal_error` | Lỗi trong mã của mình | Đọc dòng cuối của đoạn `Traceback` trong log |
| `ModuleNotFoundError` | `requirements.txt` có thư viện mới, image còn bản cũ | `docker compose up --build` |
