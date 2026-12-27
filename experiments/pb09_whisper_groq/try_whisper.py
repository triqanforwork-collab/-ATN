"""PB-09: thử Whisper large-v3-turbo qua Groq API với 1 file ghi âm.

Chạy:  python experiments/pb09_whisper_groq/try_whisper.py <file_ghi_am>
Khóa đọc từ GROQ_API_KEY (biến môi trường hoặc file .env ở thư mục gốc repo).
In văn bản, bảng từ + thời điểm bắt đầu/kết thúc, và lưu JSON thô cạnh file ghi âm.
Chỉ dùng thư viện chuẩn để chưa phải cài gì; backend thật sẽ dùng httpx.
"""
import json
import mimetypes
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

URL = "https://api.groq.com/openai/v1/audio/transcriptions"
MODEL = "whisper-large-v3-turbo"
ROOT = Path(__file__).resolve().parents[2]
for _s in (sys.stdout, sys.stderr):
    _s.reconfigure(encoding="utf-8")  # console Windows mặc định cp1252, hỏng chữ tiếng Việt


def load_key() -> str:
    key = os.environ.get("GROQ_API_KEY")
    env = ROOT / ".env"
    if not key and env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            if line.startswith("GROQ_API_KEY="):
                key = line.split("=", 1)[1].strip().strip('"')
    if not key:
        sys.exit("Thiếu GROQ_API_KEY: chép .env.example thành .env và điền khóa.")
    return key


def multipart(fields: list[tuple[str, str]], file_path: Path) -> tuple[bytes, str]:
    # Groq nhận form-data giống API của OpenAI; tự ghép để khỏi cần thư viện requests.
    b = uuid.uuid4().hex
    parts = [f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode() for k, v in fields]
    ctype = mimetypes.guess_type(file_path.name)[0] or "application/octet-stream"
    parts.append(
        f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="{file_path.name}"\r\n'
        f"Content-Type: {ctype}\r\n\r\n".encode() + file_path.read_bytes() + b"\r\n"
    )
    parts.append(f"--{b}--\r\n".encode())
    return b"".join(parts), f"multipart/form-data; boundary={b}"


def transcribe(file_path: Path, key: str) -> tuple[dict, float]:
    body, ctype = multipart(
        [
            ("model", MODEL),
            ("language", "en"),
            ("temperature", "0"),
            ("response_format", "verbose_json"),
            ("timestamp_granularities[]", "word"),
            ("timestamp_granularities[]", "segment"),
        ],
        file_path,
    )
    req = urllib.request.Request(
        URL, data=body, headers={"Authorization": f"Bearer {key}", "Content-Type": ctype, "User-Agent": "python-client/1.0"}
    )
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            data = json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"Groq trả lỗi {e.code}: {e.read().decode(errors='replace')[:500]}")
    return data, (time.perf_counter() - t0) * 1000


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    audio = Path(sys.argv[1])
    data, ms = transcribe(audio, load_key())
    out = audio.with_suffix(".groq.json")
    out.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")

    words = data.get("words") or []
    print(f"Mô hình: {MODEL} | độ trễ: {ms:.0f} ms | thời lượng: {data.get('duration')} s")
    print(f"Văn bản: {data.get('text', '').strip()}\n")
    print(f"{'Từ':<16}{'Bắt đầu':>9}{'Kết thúc':>10}")
    for w in words:
        print(f"{w['word']:<16}{w['start']:>9.2f}{w['end']:>10.2f}")
    print(f"\n{len(words)} từ có timestamps. JSON thô: {out}")
    if not words:
        sys.exit("Không có timestamps từng từ: kiểm tra lại timestamp_granularities.")


if __name__ == "__main__":
    main()
