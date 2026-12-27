"""Tài khoản: đăng ký, đăng nhập, quên mật khẩu, đăng xuất, đồng ý xử lý dữ liệu, khảo sát đầu vào (SRS mục 3.1–3.3, 6.3)."""
import asyncio
import hashlib
import hmac
import os
import re
import secrets
import shutil
import smtplib
import ssl
from datetime import datetime
from email.message import EmailMessage
from email.utils import formataddr
from typing import Annotated, Literal

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError
from fastapi import APIRouter, BackgroundTasks
from pydantic import AfterValidator, BaseModel, Field, StringConstraints

from app import conversation
from app.auth import LOGIN, RESET, SECRET, CurrentUser, create_token, read_token
from app.db import Db
from app.errors import ApiError, log

router = APIRouter(prefix="/api/v1", tags=["Tài khoản"])

EMAIL = re.compile(r"[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)+")
PHONE = re.compile(r"\+84[1-9][0-9]{8,10}")


def normalize(identifier: str) -> str:
    """Email về chữ thường để Thu@... và thu@... là một tài khoản. Chỉ nhận ký tự an toàn vì chuỗi này đi vào thư gửi đi."""
    identifier = identifier.strip().lower()
    if len(identifier) > 254 or not (EMAIL.fullmatch(identifier) or PHONE.fullmatch(identifier)):
        raise ValueError
    return identifier


Identifier = Annotated[str, AfterValidator(normalize)]
NewPassword = Annotated[str, Field(min_length=6, max_length=128)]
FullName = Annotated[str, StringConstraints(strip_whitespace=True, min_length=2, max_length=100)]


Level = Literal["A2", "B1", "B2"]
Goal = Literal["travel", "interview", "work"]


class Me(BaseModel):
    id: int
    full_name: str
    email: str | None
    phone: str | None
    settings: dict
    consent_at: datetime | None
    # Từ đây xuống là kết quả khảo sát đầu vào, trống khi survey_done còn là false.
    survey_done: bool
    level: Level | None
    goal: Goal | None
    field: str | None
    minutes_per_day: int | None
    self_weaknesses: list[str]


class LoggedIn(BaseModel):
    token: str
    user: Me


ME = ("id, full_name, email, phone, settings, consent_at, survey_done_at IS NOT NULL AS survey_done, "
      "level, goal, field, minutes_per_day, self_weaknesses")


def logged_in(user: dict) -> dict:
    return {"token": create_token(user, LOGIN), "user": user}


# ===== Mật khẩu =====

# argon2id, 19 MiB, 2 vòng: mức OWASP khuyên dùng. Cố ý chậm (vài chục mili giây) để kẻ lấy được CSDL khó dò mật khẩu,
# nên phải chạy ở luồng khác, không thì cả máy chủ đứng chờ.
hasher = PasswordHasher(time_cost=2, memory_cost=19456, parallelism=1)
DUMMY_HASH = hasher.hash(secrets.token_hex(16))


def check_password(password_hash: str, password: str) -> bool:
    try:
        return hasher.verify(password_hash, password)
    except VerifyMismatchError:
        return False


class NewAccount(BaseModel):
    """Phần chung của hai cách đăng ký: bằng mật khẩu và bằng Google."""
    full_name: FullName
    # Dưới 16 tuổi thì cha mẹ hoặc người giám hộ phải đồng ý. Đây là lời tự khai, máy chủ chỉ ghi nhận chứ không kiểm
    # chứng được, và không hỏi ngày sinh vì không dùng vào việc gì.
    age_confirmed: Literal[True]


class Registration(NewAccount):
    identifier: Identifier
    password: NewPassword


@router.post("/auth/register", status_code=201, response_model=LoggedIn)
async def register(new: Registration, db: Db):
    """Tạo tài khoản và đăng nhập luôn."""
    password_hash = await asyncio.to_thread(hasher.hash, new.password)
    email, phone = (None, new.identifier) if new.identifier.startswith("+") else (new.identifier, None)
    # CSDL tự chặn trùng (UNIQUE), nên hai người gửi cùng lúc cũng chỉ một người tạo được.
    result = await db.execute(f"INSERT INTO users (full_name, email, phone, password_hash, age_confirmed_at) "
                              f"VALUES (%s, %s, %s, %s, now()) ON CONFLICT DO NOTHING RETURNING {ME}, token_version",
                              [new.full_name, email, phone, password_hash])
    user = await result.fetchone()
    if user is None:
        raise ApiError(409, "account_exists", "Email hoặc số điện thoại này đã có tài khoản. Bạn hãy đăng nhập.")
    return logged_in(user)


class Credentials(BaseModel):
    identifier: Identifier
    password: Annotated[str, Field(max_length=128)]


async def check_login(who: Credentials, db: Db, admin: bool = False) -> dict:
    """Kiểm tra mật khẩu. Sai 5 lần liên tiếp thì khóa 15 phút (NFR-04). admin=True thì chỉ nhận quản trị viên."""
    # Tính lượt này là sai ngay từ đầu, đúng mật khẩu thì xóa sau. So xong mới đếm thì 100 lời gọi cùng lúc
    # đều kịp thử mật khẩu trước khi bộ đếm tăng.
    result = await db.execute(f"""
        UPDATE users SET failed_logins = CASE WHEN failed_logins >= 5 THEN 1 ELSE failed_logins + 1 END,
                         login_locked_until = CASE WHEN failed_logins = 4 THEN now() + interval '15 minutes' END
        WHERE (email = %(who)s OR phone = %(who)s) AND NOT is_locked AND password_hash IS NOT NULL
              AND (login_locked_until IS NULL OR login_locked_until <= now()) AND (NOT %(admin)s OR role = 'admin')
        RETURNING {ME}, token_version, password_hash""", {"who": who.identifier, "admin": admin})
    user = await result.fetchone()
    await db.commit()  # lưu ngay: báo lỗi ở dưới sẽ hủy những gì chưa lưu
    # Không có tài khoản cũng băm một lần, để thời gian trả lời không lộ ra điều đó.
    correct = await asyncio.to_thread(check_password, user["password_hash"] if user else DUMMY_HASH, who.password)
    if not (user and correct):
        # Sai mật khẩu, không có tài khoản, bị khóa, chưa đặt mật khẩu: cùng một câu, để không ai dò được email nào
        # có tài khoản, email nào là quản trị viên.
        if admin:
            raise ApiError(401, "login_failed", "Email hoặc mật khẩu không đúng. Sai 5 lần liên tiếp thì phải chờ 15 phút.")
        raise ApiError(401, "login_failed", "Email, số điện thoại hoặc mật khẩu chưa đúng. Nếu bạn đăng ký bằng Google, "
                                            "hãy bấm Tiếp tục với Google. Sai 5 lần liên tiếp thì phải chờ 15 phút.")
    # Quản trị viên đăng nhập ứng dụng người học thì không tính là đang dùng web quản trị (xem current_user ở auth.py).
    await db.execute("UPDATE users SET failed_logins = 0, login_locked_until = NULL, last_active_at = "
                     "CASE WHEN role = 'admin' AND NOT %s THEN last_active_at ELSE now() END WHERE id = %s", [admin, user["id"]])
    return user


@router.post("/auth/login", response_model=LoggedIn)
async def login(who: Credentials, db: Db):
    """Đăng nhập bằng mật khẩu."""
    return logged_in(await check_login(who, db))


# ===== Google =====

google_keys = jwt.PyJWKClient("https://www.googleapis.com/oauth2/v3/certs", timeout=10)


def read_google_token(token: str, client_id: str) -> dict:
    """Kiểm tra ID token do chính Google ký, cho đúng ứng dụng WeeSay và còn hạn. Không cần client secret."""
    key = google_keys.get_signing_key_from_jwt(token)
    return jwt.decode(token, key, ["RS256"], audience=client_id, leeway=30,  # leeway: đồng hồ hai máy lệch nhau vài giây
                      issuer=["https://accounts.google.com", "accounts.google.com"],
                      options={"require": ["exp", "iss", "aud", "sub"]})


class GoogleUser(BaseModel):
    """Phần WeeSay dùng trong ID token."""
    sub: str  # mã cố định của tài khoản Google; email thì chủ tài khoản đổi được
    email: str | None
    name: str


async def google_user(id_token: str) -> GoogleUser:
    unavailable = ApiError(503, "google_unavailable", "Chưa đăng nhập bằng Google được. Bạn thử lại sau, "
                                                      "hoặc dùng email hay số điện thoại.")
    client_id = os.environ.get("GOOGLE_CLIENT_ID")
    if not client_id:
        raise unavailable
    try:
        claims = await asyncio.to_thread(read_google_token, id_token, client_id)
    except jwt.PyJWKClientConnectionError as e:
        log.error("Không tải được khóa công khai của Google: %s", type(e).__name__)
        raise unavailable
    except jwt.PyJWTError as e:
        log.warning("ID token của Google không hợp lệ: %s", type(e).__name__)
        raise ApiError(401, "google_failed", "Google chưa xác nhận được tài khoản. Bạn thử lại nhé.")
    email = claims["email"].lower() if claims.get("email_verified") is True and claims.get("email") else None
    return GoogleUser(sub=claims["sub"], email=email, name=(claims.get("name") or "").strip()[:100])


async def find_google_account(who: GoogleUser, db: Db) -> dict | None:
    """Tài khoản WeeSay của người dùng Google này, None là chưa có."""
    result = await db.execute(f"SELECT {ME}, token_version, is_locked FROM users WHERE google_sub = %s", [who.sub])
    user = await result.fetchone()
    if user is None:
        result = await db.execute("SELECT id FROM users WHERE email = %s", [who.email])
        if await result.fetchone():
            # Email đã có tài khoản mật khẩu. Không tự gộp: đăng ký không bắt xác minh email, nên người tạo tài khoản đó
            # có thể không phải chủ email, gộp là họ vào được tài khoản của chủ thật.
            raise ApiError(409, "account_exists", "Email này đã có tài khoản WeeSay dùng mật khẩu. Bạn hãy đăng nhập "
                                                  "bằng mật khẩu, hoặc bấm Quên mật khẩu để đặt lại.")
    elif user["is_locked"]:
        # Khác với đăng nhập bằng mật khẩu: Google đã xác nhận đây là chủ tài khoản nên nói thẳng được.
        raise ApiError(403, "account_locked", "Tài khoản này đang bị khóa nên chưa đăng nhập được.")
    return user


class GoogleLogin(BaseModel):
    id_token: Annotated[str, Field(max_length=8192)]


class NewToWeeSay(BaseModel):
    """Chưa có tài khoản: ứng dụng hỏi tên và xác nhận tuổi rồi gọi /auth/google/register."""
    suggested_name: str


@router.post("/auth/google", response_model=LoggedIn | NewToWeeSay)
async def google_login(body: GoogleLogin, db: Db):
    """Đăng nhập bằng Google. Người mới thì chưa lưu gì cả, để họ còn đổi ý được."""
    who = await google_user(body.id_token)
    user = await find_google_account(who, db)
    return logged_in(user) if user else {"suggested_name": who.name}


class GoogleRegistration(GoogleLogin, NewAccount):
    pass


@router.post("/auth/google/register", status_code=201, response_model=LoggedIn)
async def google_register(new: GoogleRegistration, db: Db):
    """Tạo tài khoản cho người dùng Google. Gửi lại lần nữa thì vào tài khoản đã tạo."""
    who = await google_user(new.id_token)
    await db.execute("INSERT INTO users (full_name, email, google_sub, age_confirmed_at) VALUES (%s, %s, %s, now()) "
                     "ON CONFLICT DO NOTHING", [new.full_name, who.email, who.sub])
    return logged_in(await find_google_account(who, db))


# ===== Quên mật khẩu =====

def hash_code(identifier: str, code: str) -> str:
    """Băm kèm khóa của máy chủ: chỉ có 1 triệu mã, băm thường thì ai đọc được CSDL thử hết trong một giây."""
    return hmac.new(SECRET.encode(), f"{identifier}:{code}".encode(), hashlib.sha256).hexdigest()


def can_send(identifier: str) -> bool:
    names = ("SMS_TO_LOG",) if identifier.startswith("+") else ("SMTP_USER", "SMTP_PASSWORD")
    return all(os.environ.get(name) for name in names)


def send_code(identifier: str, code: str) -> None:
    if identifier.startswith("+"):
        # ponytail: SMS giả lập, chỉ máy dev bật. Nối nhà cung cấp SMS thật trước đợt người dùng thử (sprint 11).
        log.warning("SMS giả lập tới số có đuôi %s, mã OTP là %s", identifier[-3:], code)
        return
    user = os.environ["SMTP_USER"]
    mail = EmailMessage()
    mail["Subject"] = "Mã đặt lại mật khẩu WeeSay"
    mail["From"] = formataddr(("WeeSay", user))
    mail["To"] = identifier
    mail.set_content(f"Chào bạn,\n\nMã đặt lại mật khẩu WeeSay của bạn là: {code}\n\n"
                     "Mã có hiệu lực trong 3 phút. Đừng đưa mã này cho ai, kể cả người tự xưng là WeeSay.\n"
                     "Nếu bạn không yêu cầu đặt lại mật khẩu thì hãy bỏ qua thư này.\n\nWeeSay\n")
    try:
        with smtplib.SMTP("smtp.gmail.com", 587, timeout=15) as smtp:
            smtp.starttls(context=ssl.create_default_context())
            # Google hiện mật khẩu ứng dụng thành 4 nhóm cách nhau, chép nguyên vào .env cũng được.
            smtp.login(user, os.environ["SMTP_PASSWORD"].replace(" ", ""))
            smtp.send_message(mail)
    except OSError as e:  # lỗi SMTP và lỗi mạng; nội dung lỗi có thể có địa chỉ người nhận nên chỉ ghi tên
        log.error("Không gửi được email OTP: %s", type(e).__name__)


class Who(BaseModel):
    identifier: Identifier


@router.post("/auth/otp", status_code=202)
async def request_code(who: Who, background: BackgroundTasks, db: Db):
    """Gửi mã 6 số. Không có tài khoản, hoặc xin lại khi chưa đủ 60 giây, cũng nhận cùng câu trả lời."""
    if not can_send(who.identifier):
        log.error("Chưa cấu hình kênh gửi OTP, xem backend/README.md")
        raise ApiError(503, "otp_unavailable", "Hiện chưa gửi được mã. Bạn thử lại sau nhé.")
    code = f"{secrets.randbelow(10**6):06}"
    # Mã sống 180 giây, nên còn hơn 120 giây nghĩa là vừa gửi chưa đủ 60 giây.
    result = await db.execute("""
        UPDATE users SET otp_hash = %(hash)s, otp_expires_at = now() + interval '180 seconds', otp_attempts = 0
        WHERE (email = %(who)s OR phone = %(who)s) AND NOT is_locked
              AND (otp_expires_at IS NULL OR otp_expires_at <= now() + interval '120 seconds')
        RETURNING id""", {"hash": hash_code(who.identifier, code), "who": who.identifier})
    if await result.fetchone():
        # Gửi sau khi đã trả lời: chờ Gmail thì email có tài khoản sẽ trả lời chậm hơn hẳn, tức là lộ.
        background.add_task(send_code, who.identifier, code)
    return {"message_vi": "Nếu đúng là tài khoản WeeSay, bạn sẽ nhận được mã 6 số trong giây lát."}


class Code(Who):
    code: Annotated[str, Field(pattern=r"^[0-9]{6}$")]


@router.post("/auth/otp/verify")
async def verify_code(body: Code, db: Db) -> dict[Literal["reset_token"], str]:
    """Đổi mã OTP lấy mã đặt lại mật khẩu, dùng được trong 10 phút."""
    # Đếm lượt thử trước khi so, như lúc đăng nhập.
    result = await db.execute("""
        UPDATE users SET otp_attempts = otp_attempts + 1
        WHERE (email = %(who)s OR phone = %(who)s) AND NOT is_locked AND otp_expires_at > now() AND otp_attempts < 5
        RETURNING id, token_version, otp_hash""", {"who": body.identifier})
    user = await result.fetchone()
    await db.commit()
    if not (user and hmac.compare_digest(user["otp_hash"], hash_code(body.identifier, body.code))):
        raise ApiError(422, "otp_invalid", "Mã chưa đúng hoặc đã hết hiệu lực. Nhập sai 5 lần thì phải gửi lại mã.")
    # So otp_hash lần nữa: hai lời gọi cùng mang mã đúng thì chỉ một lời gọi đổi được.
    result = await db.execute("UPDATE users SET otp_hash = NULL, otp_expires_at = NULL WHERE id = %s AND otp_hash = %s "
                              "RETURNING id", [user["id"], user["otp_hash"]])
    if await result.fetchone() is None:
        raise ApiError(422, "otp_invalid", "Mã này đã được dùng.")
    return {"reset_token": create_token(user, RESET)}


class PasswordReset(BaseModel):
    reset_token: str
    password: NewPassword


@router.post("/auth/password", status_code=204)
async def reset_password(body: PasswordReset, db: Db) -> None:
    """Đặt mật khẩu mới. Mọi phiên đang đăng nhập và chính mã đặt lại này hết hiệu lực vì token_version tăng."""
    claims = read_token(body.reset_token, RESET)
    changed = None
    if claims:
        password_hash = await asyncio.to_thread(hasher.hash, body.password)
        result = await db.execute("""
            UPDATE users SET password_hash = %s, token_version = token_version + 1, failed_logins = 0,
                             login_locked_until = NULL, otp_hash = NULL, otp_expires_at = NULL
            WHERE id = %s AND token_version = %s AND NOT is_locked RETURNING id""", [password_hash, *claims])
        changed = await result.fetchone()
    if changed is None:
        raise ApiError(401, "reset_expired", "Đã quá thời gian đặt lại mật khẩu. Bạn hãy xin mã mới.")


# ===== Đang đăng nhập =====

@router.post("/auth/logout", status_code=204)
async def logout(user: CurrentUser, db: Db) -> None:
    """Đăng xuất trên mọi thiết bị (FR-AUTH-12)."""
    await db.execute("UPDATE users SET token_version = token_version + 1 WHERE id = %s", [user["id"]])


@router.get("/me", response_model=Me)
async def get_me(user: CurrentUser, db: Db):
    result = await db.execute(f"SELECT {ME} FROM users WHERE id = %s", [user["id"]])
    return await result.fetchone()


@router.put("/me/consent", response_model=Me)
async def give_consent(user: CurrentUser, db: Db):
    """Ghi nhận đồng ý xử lý dữ liệu. Gửi lại thì giữ ngày đồng ý đầu tiên."""
    result = await db.execute(f"UPDATE users SET consent_at = coalesce(consent_at, now()) WHERE id = %s RETURNING {ME}",
                              [user["id"]])
    return await result.fetchone()


class Survey(BaseModel):
    """Năm bước của khảo sát đầu vào (FR-SURV-01). Giá trị ngoài danh sách thì FastAPI trả 422, không vào tới CSDL."""
    level: Level
    goal: Goal
    # Bỏ qua bước này thì ứng dụng gửi null hoặc chuỗi trống, CSDL đều lưu là trống.
    field: Annotated[str, StringConstraints(strip_whitespace=True, max_length=100)] | None = None
    minutes_per_day: Literal[5, 10, 15, 30]
    # set: chọn trùng thì chỉ giữ một.
    self_weaknesses: set[Literal["tense", "article", "preposition", "sva", "word_order", "vocab", "fluency"]]


@router.put("/me/survey", response_model=Me)
async def save_survey(survey: Survey, user: CurrentUser, db: Db):
    """Lưu khảo sát đầu vào. Làm lại thì ghi đè; lịch sử luyện và ngày đồng ý xử lý dữ liệu giữ nguyên."""
    result = await db.execute(f"UPDATE users SET level = %s, goal = %s, field = %s, minutes_per_day = %s, "
                              f"self_weaknesses = %s, survey_done_at = now() WHERE id = %s RETURNING {ME}",
                              [survey.level, survey.goal, survey.field or None, survey.minutes_per_day,
                               sorted(survey.self_weaknesses), user["id"]])
    return await result.fetchone()


# ===== Xóa tài khoản =====

async def delete_account(user_id: int, db: Db) -> None:
    """Xóa người học cùng phiên luyện, bản ghi âm, hồ sơ lỗi, tiến độ (FR-ACC-04). Số liệu gọi AI giữ lại nhưng không còn
    trỏ tới ai. Tệp xóa trước khi CSDL lưu: xóa tệp hỏng thì tài khoản còn nguyên để làm lại, không sót bản ghi âm."""
    await db.execute("DELETE FROM users WHERE id = %s", [user_id])
    folder = conversation.AUDIO_DIR / str(user_id)
    try:
        if folder.exists():
            await asyncio.to_thread(shutil.rmtree, folder)
    except OSError as e:
        log.error("Chưa xóa được bản ghi âm của tài khoản %s: %s", user_id, type(e).__name__)
        raise ApiError(500, "delete_failed", "Chưa xóa được bản ghi âm nên tài khoản vẫn còn nguyên. Bạn thử lại sau.")
