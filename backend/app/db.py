"""Kết nối PostgreSQL. Viết SQL thẳng, không qua ORM: db/schema.sql là nguồn duy nhất của các bảng."""
import os
import re
from pathlib import Path
from typing import Annotated

from fastapi import Depends, Request
from psycopg import AsyncConnection
from psycopg.rows import DictRow, dict_row
from psycopg_pool import AsyncConnectionPool

SCHEMA = Path(__file__).resolve().parent.parent / "db" / "schema.sql"
TABLES = len(re.findall(r"^CREATE TABLE ", SCHEMA.read_text("utf-8"), re.M))


def create_pool() -> AsyncConnectionPool:
    """Một nhóm kết nối mở sẵn để các lời gọi API dùng chung, đỡ phải kết nối lại CSDL mỗi lần."""
    return AsyncConnectionPool(
        os.environ["DATABASE_URL"],
        open=False,  # main.py mở khi máy chủ bật
        # Rảnh thì giữ 1 kết nối, đông thì tăng tới 10. Giữ sẵn nhiều thì CSDL khởi động lại là chết cả loạt,
        # pool dò từng cái, mỗi lần chờ lâu gấp đôi, nên lời gọi đầu tiên hết giờ.
        min_size=1,
        max_size=10,
        timeout=5,  # CSDL không trả lời thì báo lỗi sau 5 giây, mặc định là 30 giây
        check=AsyncConnectionPool.check_connection,  # thử kết nối trước khi cho mượn, chết thì bỏ
        kwargs={"row_factory": dict_row},  # mỗi dòng kết quả là một dict
    )


async def connection(request: Request):
    """Mượn một kết nối cho một lời gọi API. Xong việc thì lưu (commit), có lỗi thì hủy mọi thay đổi."""
    async with request.app.state.pool.connection() as conn:
        yield conn


# Dùng trong API: async def ten_ham(db: Db): await db.execute("SELECT ... WHERE id = %s", [id])
# Giá trị luôn truyền riêng qua %s, không ghép vào câu SQL (chống SQL injection).
# scope="function": lưu xong mới trả lời, nên lỗi lúc lưu không bị báo nhầm là thành công.
Db = Annotated[AsyncConnection[DictRow], Depends(connection, scope="function")]
