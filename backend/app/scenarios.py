"""Tình huống luyện nói: danh sách và chi tiết (PB-30, SRS FR-SCN-01..03)."""
from typing import Literal

from fastapi import APIRouter
from pydantic import BaseModel

from app.auth import CurrentUser
from app.db import Db
from app.errors import ApiError

router = APIRouter(prefix="/api/v1", tags=["Tình huống"])


class ScenarioItem(BaseModel):
    """Một dòng trong danh sách."""
    id: str
    title_vi: str
    level: Literal["A2", "B1", "B2"]
    goal: Literal["travel", "interview", "work"]
    vocab_count: int
    milestone_count: int


@router.get("/scenarios", response_model=list[ScenarioItem])
async def list_scenarios(user: CurrentUser, db: Db):
    """Các tình huống đang hiển thị, dễ trước khó sau."""
    result = await db.execute("""
        SELECT id, title_vi, level, goal, cardinality(target_vocab) AS vocab_count,
               jsonb_array_length(milestones) AS milestone_count
        FROM scenarios WHERE status = 'visible' ORDER BY level, goal, id""")
    return await result.fetchall()


class Milestone(BaseModel):
    id: str
    description_vi: str


class ScenarioDetail(BaseModel):
    """Những gì người học xem trước khi luyện. Không có ai_facts (thông tin chỉ dành cho AI) và loại lỗi hay gặp:
    response_model bỏ mọi cột không khai báo ở đây, nên lỡ SELECT thừa cũng không lộ ra ngoài."""
    id: str
    title_vi: str
    title_en: str
    level: Literal["A2", "B1", "B2"]
    goal: Literal["travel", "interview", "work"]
    description_vi: str
    ai_role: str
    user_role: str
    opening_line: str
    target_vocab: list[str]
    milestones: list[Milestone]


@router.get("/scenarios/{scenario_id}", response_model=ScenarioDetail)
async def get_scenario(scenario_id: str, user: CurrentUser, db: Db):
    result = await db.execute("SELECT * FROM scenarios WHERE id = %s AND status = 'visible'", [scenario_id])
    scenario = await result.fetchone()
    if scenario is None:
        raise ApiError(404, "not_found", "Không tìm thấy tình huống này.")
    return scenario
