"""PB-25: kiểm tra đăng ký, đăng nhập, quên mật khẩu, Google, đăng xuất. Chạy khi `docker compose up` đang bật:

    docker compose exec backend python tests/test_account.py

PostgreSQL là thật, trong CSDL riêng tên weesay_test_account. Hộp thư và khóa công khai của Google là bản giả.
"""
import asyncio
import io
import json
import logging
import os
import re
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import httpx2
import jwt
import psycopg
from cryptography.hazmat.primitives.asymmetric import rsa

URL = os.environ["DATABASE_URL"]
TEST_URL = URL.rsplit("/", 1)[0] + "/weesay_test_account"
CLIENT_ID = "weesay.apps.googleusercontent.com"
os.environ |= {"DATABASE_URL": TEST_URL, "JWT_SECRET": "bi-mat-" * 6, "SMTP_USER": "weesay@gmail.com",
               "SMTP_PASSWORD": "abcd efgh ijkl mnop", "GOOGLE_CLIENT_ID": CLIENT_ID, "SMS_TO_LOG": "1",
               "WEB_ORIGINS": "http://127.0.0.1:8765"}

from app import account
from app.db import SCHEMA
from app.main import app

with psycopg.connect(URL, autocommit=True) as conn:
    conn.execute("DROP DATABASE IF EXISTS weesay_test_account WITH (FORCE)")
    conn.execute("CREATE DATABASE weesay_test_account")
with psycopg.connect(TEST_URL) as conn:
    conn.execute(SCHEMA.read_text("utf-8"))
log = io.StringIO()
logging.getLogger("uvicorn.error").addHandler(logging.StreamHandler(log))

# ===== Hộp thư giả =====
mails = []
smtp_error = None


class FakeSmtp:
    def __init__(self, host, port, timeout):
        assert (host, port) == ("smtp.gmail.com", 587) and timeout
        self.secure = False

    def __enter__(self):
        return self

    def __exit__(self, *_):
        pass

    def starttls(self, context):
        assert context.check_hostname, "phải kiểm tra chứng chỉ của máy chủ thư"
        self.secure = True

    def login(self, user, password):
        assert self.secure and (user, password) == ("weesay@gmail.com", "abcdefghijklmnop")
        if smtp_error:
            raise smtp_error

    def send_message(self, mail):
        mails.append(mail)


account.smtplib.SMTP = FakeSmtp

# ===== Google giả: chữ ký thật, chỉ thay chỗ tải khóa công khai =====
google_key, other_key = (rsa.generate_private_key(public_exponent=65537, key_size=2048) for _ in range(2))
public = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(google_key.public_key())) | {"kid": "k1", "use": "sig", "alg": "RS256"}
account.google_keys.fetch_data = lambda: {"keys": [public]}


def id_token(key=google_key, **changes) -> str:
    claims = {"iss": "https://accounts.google.com", "aud": CLIENT_ID, "sub": "g-1", "email": "Lan@Gmail.com",
              "email_verified": True, "name": "Lan Trần", "iat": time.time(), "exp": time.time() + 3600} | changes
    return jwt.encode(claims, key, "RS256", headers={"kid": "k1"})


# ===== Gọi API như ứng dụng =====
api = httpx2.AsyncClient(transport=httpx2.ASGITransport(app), base_url="http://thu/api/v1")


async def sql(query: str, *params) -> list[dict]:
    async with app.state.pool.connection() as db:
        result = await db.execute(query, params)
        return await result.fetchall() if result.description else []


async def post(path: str, token: str | None = None, **body) -> httpx2.Response:
    return await api.post(path, json=body, headers={"Authorization": f"Bearer {token}"} if token else {})


async def me(token: str | None) -> httpx2.Response:
    return await api.get("/me", headers={"Authorization": f"Bearer {token}"} if token else {})


async def login(identifier: str, password: str) -> httpx2.Response:
    return await post("/auth/login", identifier=identifier, password=password)


def failed(r: httpx2.Response, status: int, code: str) -> bool:
    assert (r.status_code, r.json()["code"]) == (status, code) and r.json()["message_vi"], (r.status_code, r.text)
    return True


def ok(r: httpx2.Response, status: int = 200) -> dict:
    assert r.status_code == status, (r.status_code, r.text)
    return r.json()


async def main() -> None:
    global smtp_error
    # 1. Đăng ký bằng email: đưa về chữ thường, vào được ngay, mật khẩu không nằm trong CSDL.
    created = ok(await post("/auth/register", full_name="  Minh Thu ", identifier=" Thu@Example.com ", password="thu12345"), 201)
    token, user = created["token"], created["user"]
    expected = {"full_name": "Minh Thu", "email": "thu@example.com", "phone": None, "level": None, "goal": None,
                "settings": {}, "consent_at": None, "survey_done": False}
    assert {k: v for k, v in user.items() if k != "id"} == expected, user
    assert ok(await me(token)) == user
    row = (await sql("SELECT * FROM users"))[0]
    assert row["password_hash"].startswith("$argon2id$") and "thu12345" not in str(row)
    #    Số điện thoại cũng vậy.
    phone = ok(await post("/auth/register", full_name="Nam", identifier="+84987654321", password="nam12345"), 201)
    assert phone["user"]["phone"] == "+84987654321" and phone["user"]["email"] is None

    # 2. Dữ liệu sai thì không tạo tài khoản. Trùng thì 409, kể cả khi khác chữ hoa hoặc hai người gửi cùng lúc.
    good = {"full_name": "Minh", "identifier": "minh@example.com", "password": "minh1234"}
    for bad in ({"full_name": " M "}, {"password": "12345"}, {"password": "x" * 129}, {"identifier": "minh@example"},
                {"identifier": "a@b.com,c@d.com"}, {"identifier": "a@b.com\nBcc: c@d.com"}, {"identifier": "+840987654321"},
                {"identifier": "+8498765432"}, {"identifier": "0987654321"}, {"identifier": ""}):
        r = await post("/auth/register", **good | bad)
        failed(r, 422, "invalid_input")
        assert good["password"] not in r.text
    for taken in ("THU@example.com", "+84987654321"):
        failed(await post("/auth/register", **good | {"identifier": taken}), 409, "account_exists")
    both = await asyncio.gather(*(post("/auth/register", **good) for _ in range(2)))
    assert sorted(r.status_code for r in both) == [201, 409]
    assert len(await sql("SELECT id FROM users")) == 3

    # 3. Đăng nhập. Sai mật khẩu, không có tài khoản, bị quản trị viên khóa: không phân biệt được.
    assert ok(await login("THU@example.com", "thu12345"))["user"] == user
    assert ok(await login("+84987654321", "nam12345"))["user"] == phone["user"]
    await sql("UPDATE users SET is_locked = true WHERE email = 'minh@example.com'")
    answers = [await login("thu@example.com", "sai-mat-khau"), await login("la@example.com", "thu12345"),
               await login("minh@example.com", "minh1234")]
    assert all(failed(r, 401, "login_failed") for r in answers) and len({r.text for r in answers}) == 1
    minh = next(r for r in both if r.status_code == 201).json()["token"]
    failed(await me(minh), 401, "unauthorized")  # bị khóa thì phiên đang mở cũng hết hiệu lực

    # 4. Đăng nhập đúng xóa số lần sai. Sai 5 lần liên tiếp thì mật khẩu đúng cũng không vào được trong 15 phút.
    await login("thu@example.com", "thu12345")
    for _ in range(4):
        failed(await login("thu@example.com", "sai"), 401, "login_failed")
    ok(await login("thu@example.com", "thu12345"))
    for _ in range(5):
        failed(await login("thu@example.com", "sai"), 401, "login_failed")
    failed(await login("thu@example.com", "thu12345"), 401, "login_failed")
    wait = (await sql("SELECT login_locked_until - now() AS t FROM users WHERE email = 'thu@example.com'"))[0]["t"]
    assert 890 < wait.total_seconds() <= 900
    ok(await me(token))  # chỉ khóa việc đăng nhập, người đang dùng không bị đẩy ra
    #    Hết 15 phút thì vào được, và đếm lại từ đầu.
    await sql("UPDATE users SET login_locked_until = now() WHERE email = 'thu@example.com'")
    failed(await login("thu@example.com", "sai"), 401, "login_failed")
    ok(await login("thu@example.com", "thu12345"))
    #    Kể cả khi sai liền hai đợt: đợt sau cũng bị khóa sau 5 lần.
    for _ in range(2):
        await sql("UPDATE users SET login_locked_until = now() WHERE email = 'thu@example.com'")
        for _ in range(5):
            failed(await login("thu@example.com", "sai"), 401, "login_failed")
        failed(await login("thu@example.com", "thu12345"), 401, "login_failed")
    #    Gửi 20 lần thử cùng lúc cũng chỉ được so mật khẩu 5 lần.
    checks, real = [], account.check_password
    account.check_password = lambda hash_, password: checks.append(hash_) or real(hash_, password)
    await asyncio.gather(*(login("+84987654321", f"doan-{i}") for i in range(20)))
    account.check_password = real
    assert len(checks) == 20 and sum(h != account.DUMMY_HASH for h in checks) == 5
    await sql("UPDATE users SET login_locked_until = NULL, failed_logins = 0")

    # 5. JWT: hạn 30 ngày; thiếu, sai chữ ký, hết hạn, sai loại đều bị từ chối.
    claims = jwt.decode(token, options={"verify_signature": False})
    assert claims["exp"] - claims["iat"] == 30 * 24 * 3600 and claims["sub"] == str(user["id"])
    secret = os.environ["JWT_SECRET"]
    for bad in (None, "abc", jwt.encode(claims, "khoa-khac" * 5), jwt.encode(claims | {"exp": 1}, secret),
                jwt.encode(claims, None, "none"), jwt.encode(claims | {"aud": "reset"}, secret),
                jwt.encode(claims | {"sub": "999"}, secret)):
        failed(await me(bad), 401, "unauthorized")

    # 6. Quên mật khẩu bằng email. Email không có tài khoản nhận cùng câu trả lời, chỉ là không có thư.
    sent, unknown = [await post("/auth/otp", identifier=i) for i in ("THU@example.com", "la@example.com")]
    assert ok(sent, 202) == ok(unknown, 202) and len(mails) == 1
    assert mails[0]["To"] == "thu@example.com" and mails[0]["From"].endswith("<weesay@gmail.com>")
    code = re.search(r"\b\d{6}\b", mails[0].get_content())[0]
    row = (await sql("SELECT otp_hash, otp_expires_at - now() AS t FROM users WHERE email = 'thu@example.com'"))[0]
    assert code not in row["otp_hash"] and 170 < row["t"].total_seconds() <= 180
    #    Chưa đủ 60 giây mà xin mã nữa: trả lời y hệt, không gửi thêm thư, mã cũ vẫn dùng được.
    assert (await post("/auth/otp", identifier="thu@example.com")).text == sent.text and len(mails) == 1
    #    Tài khoản bị khóa không nhận được mã.
    await post("/auth/otp", identifier="minh@example.com")
    assert len(mails) == 1

    async def verify(code: str, identifier="thu@example.com") -> httpx2.Response:
        return await post("/auth/otp/verify", identifier=identifier, code=code)

    wrong = f"{(int(code) + 1) % 10**6:06}"
    for _ in range(4):
        failed(await verify(wrong), 422, "otp_invalid")
    failed(await verify(code, "la@example.com"), 422, "otp_invalid")
    reset = ok(await verify(code))["reset_token"]
    failed(await verify(code), 422, "otp_invalid")  # mỗi mã dùng một lần
    failed(await me(reset), 401, "unauthorized")  # mã đặt lại không dùng để đăng nhập được
    failed(await post("/auth/password", reset_token=token, password="moi12345"), 401, "reset_expired")  # và ngược lại
    #    Đang bị khóa vì sai mật khẩu thì đặt lại mật khẩu là vào được; phiên cũ và mã đặt lại hết hiệu lực.
    for _ in range(5):
        await login("thu@example.com", "sai")
    failed(await post("/auth/password", reset_token=reset, password="12345"), 422, "invalid_input")
    assert (await post("/auth/password", reset_token=reset, password="moi12345")).status_code == 204
    failed(await post("/auth/password", reset_token=reset, password="nua12345"), 401, "reset_expired")
    failed(await me(token), 401, "unauthorized")
    failed(await login("thu@example.com", "thu12345"), 401, "login_failed")
    token = ok(await login("thu@example.com", "moi12345"))["token"]

    # 7. Sai 5 lần thì mã đúng cũng bị hủy; mã quá 180 giây không dùng được; sau 60 giây xin được mã mới.
    async def new_code() -> str:
        await sql("UPDATE users SET otp_expires_at = now() + interval '119 seconds' WHERE email = 'thu@example.com'")
        before = len(mails)
        ok(await post("/auth/otp", identifier="thu@example.com"), 202)
        assert len(mails) == before + 1
        return re.search(r"\b\d{6}\b", mails[-1].get_content())[0]

    code = await new_code()
    for _ in range(5):
        failed(await verify(f"{(int(code) + 1) % 10**6:06}"), 422, "otp_invalid")
    failed(await verify(code), 422, "otp_invalid")
    code = await new_code()
    await sql("UPDATE users SET otp_expires_at = now() WHERE email = 'thu@example.com'")
    failed(await verify(code), 422, "otp_invalid")
    ok(await verify(await new_code()))
    for bad in ("12345", "abcdef", "１２３４５６"):
        failed(await verify(bad), 422, "invalid_input")

    # 8. SMS giả lập: mã hiện trong log của máy dev. Không bật thì báo thật là chưa gửi được, có tài khoản hay không cũng vậy.
    ok(await post("/auth/otp", identifier="+84987654321"), 202)
    code = re.search(r"SMS giả lập.*?(\d{6})\b", log.getvalue())[1]
    ok(await verify(code, "+84987654321"))
    os.environ["SMS_TO_LOG"] = ""
    for number in ("+84987654321", "+84911111111"):
        failed(await post("/auth/otp", identifier=number), 503, "otp_unavailable")
    password = os.environ.pop("SMTP_PASSWORD")
    failed(await post("/auth/otp", identifier="la@example.com"), 503, "otp_unavailable")
    os.environ["SMTP_PASSWORD"] = password
    #    Gmail từ chối: có nguyên nhân trong log, không có mã, không có địa chỉ người nhận.
    smtp_error = account.smtplib.SMTPAuthenticationError(535, b"thu@example.com bi tu choi")
    before = len(log.getvalue())
    await sql("UPDATE users SET otp_expires_at = NULL")
    ok(await post("/auth/otp", identifier="thu@example.com"), 202)
    text = log.getvalue()[before:]
    assert "SMTPAuthenticationError" in text and "thu@example.com" not in text and not re.search(r"\b\d{6}\b", text)
    smtp_error = None

    # 9. Google: lần đầu tạo tài khoản, lần sau vào đúng tài khoản đó dù đã đổi email.
    lan = ok(await post("/auth/google", id_token=id_token()))
    assert lan["user"]["full_name"] == "Lan Trần" and lan["user"]["email"] == "lan@gmail.com" and not lan["user"]["survey_done"]
    assert ok(await me(lan["token"])) == lan["user"]
    assert ok(await post("/auth/google", id_token=id_token(email="moi@gmail.com")))["user"] == lan["user"]
    #    Chưa có mật khẩu thì không đăng nhập bằng mật khẩu được, nhưng đặt được qua Quên mật khẩu.
    failed(await login("lan@gmail.com", "gi-cung-duoc"), 401, "login_failed")
    #    Email đã đăng ký bằng mật khẩu: không tự gộp, vì người đăng ký trước chưa chắc là chủ email.
    failed(await post("/auth/google", id_token=id_token(sub="g-2", email="thu@example.com")), 409, "account_exists")
    assert (await sql("SELECT google_sub FROM users WHERE email = 'thu@example.com'"))[0]["google_sub"] is None
    #    Google chưa xác minh email thì không lưu email đó; tên trống hoặc quá ngắn thì có tên thay.
    odd = ok(await post("/auth/google", id_token=id_token(sub="g-3", email="x@y.com", email_verified=False, name="L")))
    assert odd["user"]["email"] is None and odd["user"]["full_name"] == "Người học"
    #    Mã giả, của ứng dụng khác, hết hạn, không phải của Google.
    for bad in ("abc", id_token(other_key), id_token(aud="app-khac"), id_token(exp=time.time() - 60),
                id_token(iss="https://evil.com"), jwt.encode({"sub": "g-1", "aud": CLIENT_ID}, "x" * 32, headers={"kid": "k1"})):
        failed(await post("/auth/google", id_token=bad), 401, "google_failed")
    await sql("UPDATE users SET is_locked = true WHERE google_sub = 'g-3'")
    failed(await post("/auth/google", id_token=id_token(sub="g-3", email_verified=False)), 401, "login_failed")
    #    Không tải được khóa của Google, hoặc quên cấu hình: lỗi của dịch vụ, không đổ cho người học.
    account.google_keys = jwt.PyJWKClient("http://127.0.0.1:1/certs", timeout=1)
    failed(await post("/auth/google", id_token=id_token()), 503, "google_unavailable")
    os.environ["GOOGLE_CLIENT_ID"] = ""
    failed(await post("/auth/google", id_token=id_token()), 503, "google_unavailable")

    # 10. Đồng ý xử lý dữ liệu: chưa đồng ý thì chưa luyện nói được. Gửi lại không đổi ngày đồng ý.
    headers = {"Authorization": f"Bearer {token}"}
    start = {"scenario_id": "restaurant_order", "mode": "practice"}
    failed(await api.post("/sessions", json=start, headers=headers), 403, "consent_required")
    first = ok(await api.put("/me/consent", headers=headers))
    assert first["consent_at"] and ok(await api.put("/me/consent", headers=headers)) == first
    ok(await api.post("/sessions", json=start, headers=headers), 201)

    # 11. Đăng xuất ở một máy là đăng xuất mọi máy, không ảnh hưởng người khác. Mọi API về tài khoản đều cần đăng nhập.
    second = ok(await login("thu@example.com", "moi12345"))["token"]
    assert (await post("/auth/logout", token)).status_code == 204
    for t in (token, second):
        failed(await me(t), 401, "unauthorized")
    ok(await me(lan["token"]))
    failed(await post("/auth/logout"), 401, "unauthorized")
    failed(await api.put("/me/consent"), 401, "unauthorized")
    assert ok(await login("thu@example.com", "moi12345"))["user"]["consent_at"] == first["consent_at"]

    # 12. Trình duyệt chỉ cho trang web trong WEB_ORIGINS gọi API.
    for origin, allowed in (("http://127.0.0.1:8765", True), ("http://evil.com", False)):
        r = await api.options("/me", headers={"Origin": origin, "Access-Control-Request-Method": "GET",
                                              "Access-Control-Request-Headers": "authorization"})
        assert (r.headers.get("access-control-allow-origin") == origin) is allowed, origin

    # 13. Log không có mật khẩu, JWT, địa chỉ email.
    text = log.getvalue()
    for secret in ("thu12345", "moi12345", "thu@example.com", token, os.environ["JWT_SECRET"], "abcdefghijklmnop"):
        assert secret not in text, secret


async def run() -> None:
    async with app.router.lifespan_context(app):
        await main()


asyncio.run(run())
print("test_account OK")
