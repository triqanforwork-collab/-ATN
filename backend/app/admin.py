"""Web quản trị: đăng nhập, nhật ký thao tác và các API có ghi (SRS mục 3.10, 6.3)."""
from fastapi import APIRouter
from psycopg.types.json import Jsonb

from app.account import Credentials, check_login
from app.auth import ADMIN, create_token
from app.db import Db

router = APIRouter(prefix="/api/v1/admin", tags=["Quản trị"])


@router.post("/login")
async def admin_login(who: Credentials, db: Db):
    """Đăng nhập web quản trị. Để yên 30 phút hoặc quá 12 giờ thì phải đăng nhập lại."""
    admin = await check_login(who, db, admin=True)
    return {"token": create_token(admin, ADMIN), "admin": {key: admin[key] for key in ("id", "full_name", "email")}}


async def audit(db: Db, admin: dict, action: str, target_type: str, target_id, before: dict | None, after: dict | None) -> None:
    """Ghi một dòng nhật ký trong cùng giao dịch với thao tác: thao tác bị hủy thì dòng này cũng mất theo.
    before, after không được có dữ liệu cá nhân của người học."""
    await db.execute("INSERT INTO admin_audit_log (admin_id, action, target_type, target_id, before, after) "
                     "VALUES (%s, %s, %s, %s, %s, %s)",
                     [admin["id"], action, target_type, str(target_id), before and Jsonb(before), after and Jsonb(after)])
