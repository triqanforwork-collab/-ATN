"""Ai đang gọi API."""
import os
from typing import Annotated

from fastapi import Depends, Request

from app.errors import ApiError


async def current_user(request: Request) -> dict:
    """Người học đang đăng nhập: id và consent_at (trống là chưa đồng ý xử lý dữ liệu).

    ponytail: chưa có đăng nhập nên dùng tạm một người học thử, và chỉ khi có biến DEV_USER_EMAIL (compose.yaml đặt).
    Không có biến này thì không ai vào được. PB-25 thay thân hàm bằng kiểm tra JWT, các API khác không phải sửa.
    """
    email = os.environ.get("DEV_USER_EMAIL")
    if not email:
        raise ApiError(401, "unauthorized", "Bạn cần đăng nhập.")
    # Tự mượn kết nối rồi trả ngay, không dùng Db: Db giữ kết nối tới hết lời gọi, mà một lượt nói phải chờ AI vài giây.
    # Trong tham số của API đặt user trước db, để không lời gọi nào giữ một kết nối mà lại chờ mượn thêm cái nữa.
    async with request.app.state.pool.connection() as db:
        result = await db.execute(
            "INSERT INTO users (full_name, email, password_hash, consent_at) VALUES ('Người học thử', %s, '!', now()) "
            "ON CONFLICT (email) DO UPDATE SET last_active_at = now() RETURNING id, consent_at", [email])
        return await result.fetchone()


CurrentUser = Annotated[dict, Depends(current_user)]
