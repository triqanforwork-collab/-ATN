"""Ai đang gọi API: phát hành và kiểm tra JWT (SRS NFR-04)."""
import os
import secrets
from datetime import datetime, timedelta, timezone
from typing import Annotated

import jwt
from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.errors import ApiError

# Thiếu JWT_SECRET thì dùng khóa ngẫu nhiên: máy chủ khởi động lại là mọi người phải đăng nhập lại,
# còn hơn dùng một khóa ghi sẵn trong mã mà ai cũng biết để tự ký JWT.
SECRET = os.environ.get("JWT_SECRET") or secrets.token_hex(32)

LOGIN = "app"  # JWT đăng nhập của ứng dụng người học
ADMIN = "admin"  # JWT đăng nhập của web quản trị
RESET = "reset"  # mã đặt lại mật khẩu
LIFETIME = {LOGIN: timedelta(days=30), ADMIN: timedelta(hours=12), RESET: timedelta(minutes=10)}


def create_token(user: dict, kind: str) -> str:
    now = datetime.now(timezone.utc)
    return jwt.encode({"sub": str(user["id"]), "ver": user["token_version"], "aud": kind,
                       "iat": now, "exp": now + LIFETIME[kind]}, SECRET, "HS256")


def read_token(token: str, kind: str) -> tuple[int, int] | None:
    """Mã tài khoản và token_version ghi trong JWT. Trống nếu sai chữ ký, hết hạn hoặc sai loại."""
    try:
        claims = jwt.decode(token, SECRET, ["HS256"], audience=kind, options={"require": ["exp", "sub"]})
        return int(claims["sub"]), claims["ver"]
    except jwt.InvalidTokenError:
        return None


# auto_error=False: thiếu tiêu đề thì để hàm dưới báo lỗi theo dạng của mình. HTTPBearer còn cho nút Authorize ở /docs.
async def current_user(request: Request, bearer: Annotated[HTTPAuthorizationCredentials | None,
                                                           Depends(HTTPBearer(auto_error=False))]) -> dict:
    """Người đang đăng nhập: id, consent_at (trống là chưa đồng ý xử lý dữ liệu), role, và kind là loại JWT đang dùng."""
    user = None
    for kind in (LOGIN, ADMIN) if bearer else ():
        claims = read_token(bearer.credentials, kind)
        if claims is None:
            continue
        # Tự mượn kết nối rồi trả ngay, không dùng Db: Db giữ kết nối tới hết lời gọi, mà một lượt nói phải chờ AI vài giây.
        # Trong tham số của API đặt user trước db, để không lời gọi nào giữ một kết nối mà lại chờ mượn thêm cái nữa.
        async with request.app.state.pool.connection() as db:
            # token_version khác là đã đăng xuất hoặc đổi mật khẩu sau khi JWT này được phát hành.
            # Web quản trị để yên 30 phút thì hết phiên (FR-ADM-02), mỗi lời gọi tính lại từ đầu. Quản trị viên dùng ứng dụng
            # người học thì không tính, nếu không tab quản trị bỏ quên ở máy khác sẽ sống mãi.
            result = await db.execute("UPDATE users SET last_active_at = "
                                      "CASE WHEN role = 'admin' AND %(kind)s = 'app' THEN last_active_at ELSE now() END "
                                      "WHERE id = %(id)s AND token_version = %(version)s AND NOT is_locked "
                                      "AND (%(kind)s = 'app' OR last_active_at > now() - interval '30 minutes') "
                                      "RETURNING id, consent_at, role, %(kind)s AS kind",
                                      {"id": claims[0], "version": claims[1], "kind": kind})
            user = await result.fetchone()
    if user is None:
        raise ApiError(401, "unauthorized", "Bạn cần đăng nhập.")
    return user


CurrentUser = Annotated[dict, Depends(current_user)]


async def current_admin(user: CurrentUser) -> dict:
    """Quản trị viên đang đăng nhập vào web quản trị. JWT của ứng dụng người học sống 30 ngày nên không dùng được ở đây,
    kể cả khi tài khoản là quản trị viên."""
    if user["kind"] != ADMIN or user["role"] != "admin":
        raise ApiError(403, "forbidden", "Tài khoản này không có quyền quản trị.")
    return user


CurrentAdmin = Annotated[dict, Depends(current_admin)]
