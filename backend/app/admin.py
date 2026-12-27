"""Web quản trị: đăng nhập, nhật ký thao tác và các API có ghi (SRS mục 3.10, 6.3)."""
import re
import unicodedata
from itertools import count
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query
from psycopg.types.json import Jsonb
from pydantic import AfterValidator, BaseModel, Field, StringConstraints

from app.account import Credentials, Goal, Level, check_login, delete_account
from app.analysis import ErrorType
from app.auth import ADMIN, CurrentAdmin, create_token
from app.db import Db
from app.errors import ApiError
from app.prompts import prompt_problem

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


# ===== Danh sách chia trang =====

def paging(page: Annotated[int, Query(ge=1, le=100_000)] = 1, page_size: Annotated[int, Query(ge=1, le=100)] = 20) -> dict:
    return {"limit": page_size, "offset": (page - 1) * page_size}


Paging = Annotated[dict, Depends(paging)]


async def page_of(db: Db, columns: str, source: str, order: str, params: dict) -> dict:
    """Một trang và tổng số dòng. params gồm giá trị của các bộ lọc trong source và kết quả của paging()."""
    result = await db.execute(f"SELECT count(*) AS n FROM {source}", params)
    total = (await result.fetchone())["n"]
    result = await db.execute(f"SELECT {columns} FROM {source} ORDER BY {order} LIMIT %(limit)s OFFSET %(offset)s", params)
    return {"items": await result.fetchall(), "total": total}


# ===== Người dùng (FR-ADM-09..13) =====

@router.get("/users")
async def list_users(admin: CurrentAdmin, db: Db, paging: Paging, q: Annotated[str, Query(max_length=100)] = "",
                     level: Level | None = None, status: Literal["active", "locked"] | None = None):
    """Người học, vừa hoạt động đứng trước. Không trả mật khẩu và câu trả lời khảo sát ngoài trình độ, mục tiêu (FR-ADM-13)."""
    # Số điện thoại lưu dạng +84…, người ta hay gõ 0912 345 678.
    digits = re.sub(r"^(\+84|0+)", "", re.sub(r"[\s.-]", "", q))
    # strpos chứ không LIKE: gõ % hay _ là tìm đúng ký tự đó.
    return await page_of(
        db,
        """id, full_name, coalesce(email, phone, '') AS contact, level, goal, last_active_at, is_locked,
           CASE WHEN google_sub IS NOT NULL THEN 'google' WHEN email IS NOT NULL THEN 'email' ELSE 'phone' END AS provider,
           (SELECT count(*) FROM sessions p
            WHERE p.user_id = users.id AND EXISTS (SELECT FROM turns WHERE session_id = p.id)) AS sessions""",
        """users WHERE role = 'learner'
           AND (strpos(lower(full_name), %(q)s) > 0 OR strpos(email, %(q)s) > 0 OR strpos(phone, %(digits)s) > 0)
           AND (%(level)s::cefr_level IS NULL OR level = %(level)s::cefr_level)
           AND (%(locked)s::boolean IS NULL OR is_locked = %(locked)s)""",
        "last_active_at DESC, id",
        paging | {"q": q.strip().lower(), "digits": digits if digits.isdecimal() else None, "level": level,
                  "locked": None if status is None else status == "locked"})


async def lock_learner(db: Db, user_id: int) -> dict:
    """Giữ dòng của người học tới hết giao dịch. Quản trị viên không khóa, xóa được từ web quản trị."""
    result = await db.execute("SELECT is_locked FROM users WHERE id = %s AND role = 'learner' FOR UPDATE", [user_id])
    user = await result.fetchone()
    if user is None:
        raise ApiError(404, "not_found", "Không tìm thấy người học này.")
    return user


class UserStatus(BaseModel):
    is_locked: bool


@router.patch("/users/{user_id}", status_code=204)
async def set_user_status(user_id: int, new: UserStatus, admin: CurrentAdmin, db: Db) -> None:
    """Khóa, mở khóa. Khóa thì mọi phiên đang mở hết hiệu lực, mở khóa rồi phải đăng nhập lại."""
    before = await lock_learner(db, user_id)
    await db.execute("UPDATE users SET is_locked = %s, token_version = token_version + 1 WHERE id = %s", [new.is_locked, user_id])
    await audit(db, admin, "user.lock" if new.is_locked else "user.unlock", "user", user_id, before, new.model_dump())


@router.delete("/users/{user_id}", status_code=204)
async def delete_user(user_id: int, admin: CurrentAdmin, db: Db) -> None:
    """Xóa vĩnh viễn khi người dùng yêu cầu. Nhật ký chỉ ghi mã tài khoản."""
    await lock_learner(db, user_id)
    await delete_account(user_id, db)
    await audit(db, admin, "user.delete", "user", user_id, None, None)


# ===== Đánh dấu góp ý sai (FR-ADM-32) =====

class FlagNote(BaseModel):
    note: Annotated[str, StringConstraints(strip_whitespace=True, max_length=500)] = ""


async def set_flag(db: Db, admin: dict, turn_id: int, flagged: bool, note: str = "") -> None:
    result = await db.execute("SELECT flagged_at IS NOT NULL AS flagged FROM feedback WHERE turn_id = %s FOR UPDATE", [turn_id])
    before = await result.fetchone()
    if before is None:
        raise ApiError(404, "not_found", "Lượt này chưa có góp ý để đánh dấu.")
    await db.execute("UPDATE feedback SET flag_note = %s, flagged_by = %s, flagged_at = CASE WHEN %s THEN now() END WHERE turn_id = %s",
                     [note or None, admin["id"] if flagged else None, flagged, turn_id])
    # Không ghi nội dung ghi chú: ghi chú hay trích câu của người học, mà nhật ký còn lại sau khi tài khoản bị xóa.
    await audit(db, admin, "feedback.flag" if flagged else "feedback.unflag", "turn", turn_id, before, {"flagged": flagged})


@router.put("/turns/{turn_id}/flag", status_code=204)
async def flag_feedback(turn_id: int, new: FlagNote, admin: CurrentAdmin, db: Db) -> None:
    """Đánh dấu góp ý của một lượt là sai để xem lại. Đánh dấu lần nữa là sửa ghi chú."""
    await set_flag(db, admin, turn_id, True, new.note)


@router.delete("/turns/{turn_id}/flag", status_code=204)
async def unflag_feedback(turn_id: int, admin: CurrentAdmin, db: Db) -> None:
    await set_flag(db, admin, turn_id, False)


# ===== Prompt theo phiên bản (FR-ADM-29..31) =====

PROMPT = "id, kind, version, content, note, is_active, created_at"


class NewPrompt(BaseModel):
    kind: Literal["roleplay", "analysis"]
    content: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=20000)]
    note: Annotated[str, StringConstraints(strip_whitespace=True, max_length=200)] = ""


@router.get("/prompts")
async def list_prompts(admin: CurrentAdmin, db: Db) -> dict:
    result = await db.execute(f"SELECT {PROMPT} FROM prompt_versions ORDER BY kind, version DESC")
    return {"items": await result.fetchall()}


@router.post("/prompts", status_code=201)
async def add_prompt(new: NewPrompt, admin: CurrentAdmin, db: Db) -> dict:
    """Lưu thành phiên bản mới, chưa dùng ngay. Phiên bản đã lưu thì không sửa, vì phiên luyện cũ đang trỏ tới."""
    if problem := prompt_problem(new.kind, new.content):
        raise ApiError(422, "invalid_prompt", problem)
    # Khóa bảng rồi mới so trùng và lấy số phiên bản, nên bấm Lưu hai lần liền chỉ ra một bản.
    await db.execute("LOCK TABLE prompt_versions IN SHARE ROW EXCLUSIVE MODE")
    result = await db.execute("SELECT version FROM prompt_versions WHERE kind = %s AND btrim(content, E' \\n\\r\\t') = %s LIMIT 1",
                              [new.kind, new.content])
    if same := await result.fetchone():
        raise ApiError(409, "unchanged", f"Nội dung trùng với phiên bản {same['version']}, không cần lưu thêm.")
    result = await db.execute(f"""
        INSERT INTO prompt_versions (kind, version, content, note, created_by)
        SELECT %(kind)s, max(version) + 1, %(content)s, %(note)s, %(admin)s FROM prompt_versions WHERE kind = %(kind)s
        RETURNING {PROMPT}""", new.model_dump() | {"admin": admin["id"]})
    saved = await result.fetchone()
    await audit(db, admin, "prompt.create", "prompt", saved["id"], None,
                {"kind": saved["kind"], "version": saved["version"], "note": saved["note"]})
    return saved


@router.put("/prompts/{prompt_id}/active", status_code=204)
async def activate_prompt(prompt_id: int, admin: CurrentAdmin, db: Db) -> None:
    """Đổi bản đang dùng. Chỉ phiên bắt đầu từ lúc này mới dùng bản mới, phiên đang luyện đã ghim bản cũ."""
    await db.execute("LOCK TABLE prompt_versions IN SHARE ROW EXCLUSIVE MODE")
    result = await db.execute("""
        SELECT new.kind, new.version, old.id AS old_id, old.version AS old_version
        FROM prompt_versions new JOIN prompt_versions old ON old.kind = new.kind AND old.is_active WHERE new.id = %s""", [prompt_id])
    row = await result.fetchone()
    if row is None:
        raise ApiError(404, "not_found", "Không tìm thấy phiên bản prompt này.")
    if row["old_id"] == prompt_id:
        return
    # Tắt trước, bật sau: gộp một câu thì chỉ mục "mỗi loại một bản đang dùng" có thể báo trùng tùy thứ tự dòng.
    await db.execute("UPDATE prompt_versions SET is_active = false WHERE id = %s", [row["old_id"]])
    await db.execute("UPDATE prompt_versions SET is_active = true WHERE id = %s", [prompt_id])
    await audit(db, admin, "prompt.activate", "prompt", prompt_id, {"kind": row["kind"], "version": row["old_version"]},
                {"kind": row["kind"], "version": row["version"]})
