"""Web quản trị: đăng nhập, nhật ký thao tác và các API có ghi (SRS mục 3.10, 6.3)."""
import re
import unicodedata
from itertools import count
from typing import Annotated, Literal

from fastapi import APIRouter
from psycopg.types.json import Jsonb
from pydantic import AfterValidator, BaseModel, Field, StringConstraints

from app.account import Credentials, Goal, Level, check_login
from app.analysis import ErrorType
from app.auth import ADMIN, CurrentAdmin, create_token
from app.db import Db
from app.errors import ApiError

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


# ===== Tình huống (FR-ADM-03..08) =====

Title = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]
Text = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]


def without_repeats(words: list[str]) -> list[str]:
    """Bỏ từ trùng, không phân biệt hoa thường, giữ bản đầu."""
    return list({word.lower(): word for word in reversed(words)}.values())[::-1]


class ScenarioContent(BaseModel):
    title_vi: Title
    title_en: Title
    level: Level
    goal: Goal
    description_vi: Text
    ai_role: Text
    user_role: Text
    opening_line: Text
    target_vocab: Annotated[list[Title], Field(min_length=1, max_length=30), AfterValidator(without_repeats)]
    milestones: Annotated[list[Text], Field(min_length=2, max_length=10)]
    common_error_types: list[ErrorType]
    ai_facts: Annotated[str, StringConstraints(strip_whitespace=True, max_length=2000)]

    def row(self) -> dict:
        """Dạng lưu trong CSDL: mốc thứ nhất có mã m1, mốc thứ hai m2…"""
        return self.model_dump() | {"milestones": [{"id": f"m{i}", "description_vi": text}
                                                   for i, text in enumerate(self.milestones, 1)]}


COLUMNS = ", ".join(ScenarioContent.model_fields)
# Chỉ đếm phiên có lượt nói, vì phiên không nói câu nào cũng không vào lịch sử (FR-CONV-07).
SCENARIO = """to_jsonb(s) - 'created_at' || jsonb_build_object('sessions', (
    SELECT count(*) FROM sessions p WHERE p.scenario_id = s.id AND EXISTS (SELECT FROM turns WHERE session_id = p.id))) AS scenario"""


async def find_scenario(db: Db, scenario_id: str) -> dict:
    """Một tình huống chưa xóa. FOR UPDATE: hai người cùng sửa thì người sau chờ, nên nhật ký ghi đúng bản trước đó."""
    result = await db.execute(f"SELECT {SCENARIO} FROM scenarios s WHERE id = %s AND status <> 'deleted' FOR UPDATE",
                              [scenario_id])
    row = await result.fetchone()
    if row is None:
        raise ApiError(404, "not_found", "Không tìm thấy tình huống này.")
    return row["scenario"]


def content_of(scenario: dict) -> dict:
    return {key: scenario[key] for key in ScenarioContent.model_fields}


@router.get("/scenarios")
async def list_scenarios(admin: CurrentAdmin, db: Db):
    """Mọi tình huống chưa xóa, mới sửa đứng trước. Không chia trang vì chỉ có vài chục tình huống."""
    result = await db.execute(f"SELECT {SCENARIO} FROM scenarios s WHERE status <> 'deleted' ORDER BY updated_at DESC, id")
    items = [row["scenario"] for row in await result.fetchall()]
    return {"items": items, "total": len(items)}


@router.post("/scenarios", status_code=201)
async def create_scenario(new: ScenarioContent, admin: CurrentAdmin, db: Db):
    """Thêm tình huống. Mã lấy từ tên tiếng Anh, trùng thì thêm số, để đọc log và số liệu là biết tình huống nào."""
    plain = unicodedata.normalize("NFKD", new.title_en).encode("ascii", "ignore").decode().lower()
    base = re.sub(r"[^a-z0-9]+", "_", plain)[:50].strip("_") or "scenario"
    for n in count(1):
        scenario_id = base if n == 1 else f"{base}_{n}"
        result = await db.execute(f"INSERT INTO scenarios (id, {COLUMNS}) SELECT %s, {COLUMNS} "
                                  "FROM jsonb_populate_record(NULL::scenarios, %s) ON CONFLICT DO NOTHING",
                                  [scenario_id, Jsonb(new.row())])
        if result.rowcount:
            break
    await audit(db, admin, "scenario.create", "scenario", scenario_id, None, new.row())
    return await find_scenario(db, scenario_id)


@router.put("/scenarios/{scenario_id}")
async def update_scenario(scenario_id: str, new: ScenarioContent, admin: CurrentAdmin, db: Db):
    """Sửa tình huống. Phiên đã bắt đầu dùng bản chép riêng nên không đổi."""
    before = await find_scenario(db, scenario_id)
    await db.execute(f"UPDATE scenarios SET updated_at = now(), ({COLUMNS}) = "
                     f"(SELECT {COLUMNS} FROM jsonb_populate_record(NULL::scenarios, %s)) WHERE id = %s",
                     [Jsonb(new.row()), scenario_id])
    await audit(db, admin, "scenario.update", "scenario", scenario_id, content_of(before), new.row())
    return await find_scenario(db, scenario_id)


class ScenarioStatus(BaseModel):
    status: Literal["visible", "hidden", "deleted"]


@router.patch("/scenarios/{scenario_id}/status", status_code=204)
async def set_scenario_status(scenario_id: str, new: ScenarioStatus, admin: CurrentAdmin, db: Db) -> None:
    """Ẩn, hiện lại hoặc xóa. Xóa là đổi trạng thái: phiên cũ còn trỏ tới, và máy chủ khởi động lại không nạp lại bản gốc."""
    before = await find_scenario(db, scenario_id)
    await db.execute("UPDATE scenarios SET status = %s WHERE id = %s", [new.status, scenario_id])
    await audit(db, admin, "scenario.status", "scenario", scenario_id, {"status": before["status"]}, {"status": new.status})
