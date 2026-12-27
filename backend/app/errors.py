"""Mọi lỗi trả cho ứng dụng có dạng {"code": "...", "message_vi": "..."} (SRS mục 6.3)."""
import logging
from http import HTTPStatus

from fastapi import HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from psycopg import OperationalError
from starlette.exceptions import HTTPException as FrameworkError

log = logging.getLogger("uvicorn.error")  # log chung của máy chủ, xem bằng docker compose logs backend


def hide_query(record: logging.LogRecord) -> bool:
    """Uvicorn ghi mỗi lời gọi một dòng kèm cả đường dẫn. Phần sau dấu hỏi có thể là email, số điện thoại đang tìm nên bỏ đi."""
    client, method, path, *rest = record.args
    record.args = (client, method, path.partition("?")[0], *rest)
    return True


logging.getLogger("uvicorn.access").addFilter(hide_query)


class ApiError(HTTPException):
    """Lỗi do mình chủ động báo: raise ApiError(404, "not_found", "Không tìm thấy tình huống này.")

    Ứng dụng cần thêm dữ liệu để xử lý lỗi thì truyền tiếp, ví dụ turn_id=412.
    """

    def __init__(self, status: int, code: str, message_vi: str, **extra):
        super().__init__(status, {"code": code, "message_vi": message_vi} | extra)


def error_json(status: int, code: str, message_vi: str, headers=None) -> JSONResponse:
    return JSONResponse({"code": code, "message_vi": message_vi}, status, headers)


async def http_error(_: Request, e: FrameworkError):
    if isinstance(e, ApiError):
        return JSONResponse(e.detail, e.status_code)
    # Lỗi FastAPI tự báo, ví dụ gọi sai đường dẫn (404) hoặc sai phương thức (405).
    code = HTTPStatus(e.status_code).name.lower()
    return error_json(e.status_code, code, f"Máy chủ không nhận yêu cầu này (mã {e.status_code}).", e.headers)


async def invalid_input(_: Request, e: RequestValidationError):
    # Chỉ nêu tên trường, không nhắc lại giá trị đã gửi vì có thể là mật khẩu.
    fields = ", ".join(".".join(map(str, x["loc"][1:])) or x["loc"][0] for x in e.errors())
    return error_json(422, "invalid_input", f"Dữ liệu gửi lên không hợp lệ: {fields}.")


async def db_unavailable(_: Request, e: OperationalError):
    log.error("Lỗi CSDL: %s", e)
    return error_json(503, "db_unavailable", "Máy chủ chưa kết nối được cơ sở dữ liệu. Bạn thử lại sau ít phút.")


async def internal_error(_: Request, e: Exception):
    # Uvicorn tự ghi chi tiết lỗi vào log, không gửi cho ứng dụng.
    return error_json(500, "internal_error", "Máy chủ gặp lỗi. Bạn thử lại sau.")


HANDLERS = {
    FrameworkError: http_error,
    RequestValidationError: invalid_input,
    OperationalError: db_unavailable,
    Exception: internal_error,
}
