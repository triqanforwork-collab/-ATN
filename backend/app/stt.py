"""Nhận dạng giọng nói: gửi bản ghi cho Whisper qua Groq, nhận lại câu nói và mốc thời gian từng từ."""
import asyncio
import os
import re

import httpx2

from app.errors import ApiError, log

URL = "https://api.groq.com/openai/v1/audio/transcriptions"
FORM = {
    "model": "whisper-large-v3-turbo",
    "language": "en",
    "temperature": "0",
    "response_format": "verbose_json",
    "timestamp_granularities[]": ["word", "segment"],
}
UNREADABLE = ("invalid_media_file", "empty_audio_file", "audio_too_short")  # mã lỗi của Groq khi hỏng là do tệp
MIN_SECONDS, MAX_SECONDS = 0.5, 60


async def transcribe(http: httpx2.AsyncClient, audio: bytes, suffix: str) -> tuple[str, list[dict]]:
    """Trả về câu nói và mốc thời gian từng từ: [{"word", "start", "end"}]. Không có câu nào thì báo ApiError."""
    try:
        async with asyncio.timeout(http.timeout.read):  # hạn cho cả lời gọi; hạn của thư viện HTTP tính riêng từng chặng
            r = await http.post(
                URL, data=FORM, headers={"Authorization": f"Bearer {os.environ.get('GROQ_API_KEY')}"},
                files={"file": ("audio" + suffix, audio)})  # không gửi tên tệp gốc vì tên đó do người học đặt
        failure = f"HTTP {r.status_code}: {r.text[:300]}" if r.is_error else None
    except (TimeoutError, httpx2.HTTPError) as e:  # mất mạng, hết thời gian chờ, khóa sai dạng
        failure = type(e).__name__  # chỉ ghi tên lỗi: nội dung lỗi "khóa sai dạng" có in cả khóa
    if failure:
        if any(code in failure for code in UNREADABLE):
            raise ApiError(422, "invalid_audio", "Không đọc được bản ghi này. Bạn ghi lại nhé.")
        log.error("Nhận dạng giọng nói lỗi: %s", failure)
        raise ApiError(503, "stt_unavailable", "Dịch vụ nhận dạng giọng nói đang gặp sự cố. Bạn gửi lại nhé.")

    heard = r.json()
    if nothing_said(heard):
        raise ApiError(422, "no_speech", "Mình chưa nghe rõ. Bạn nói lại nhé.")
    if heard["duration"] > MAX_SECONDS + 1:  # thêm 1 giây vì bộ ghi âm dừng không đúng tuyệt đối
        raise ApiError(422, "invalid_audio", f"Bản ghi dài quá {MAX_SECONDS} giây. Bạn nói ngắn hơn nhé.")
    return heard["text"].strip(), heard["words"]


def nothing_said(heard: dict) -> bool:
    """Whisper luôn cố viết ra chữ, kể cả khi không ai nói, nên phải tự nhận ra.

    ponytail: luật rút từ các bản ghi giọng máy và tiếng ồn tự tạo ngày 27/12/2026; kiểm lại với giọng thật ở PB-52.
    Groq luôn trả no_speech_prob = 0 cho mô hình này nên không dùng được trường đó.
    Im lặng hẳn thì có lúc ra "Thank you." giống hệt câu thật, ở đây không nhận ra được; ứng dụng đo âm lượng và
    không gửi các bản ghi này (prototype/app/lib/data/recorder.dart).
    """
    return (
        not re.search(r"\w", heard["text"])  # tiếng ồn: chỉ ra dấu câu "."
        or heard["duration"] < MIN_SECONDS  # chạm nhầm nút micro: ra "you"
        or heard["segments"][-1]["end"] > heard["duration"] + 1  # im lặng: ra "Thank you." dài 30 giây
    )
