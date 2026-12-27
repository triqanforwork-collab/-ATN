# PB-24: image của backend. Dùng chung cho máy dev (compose.yaml ở thư mục gốc) và máy chủ thật (PB-35).
FROM python:3.13-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app

# Cài thư viện trước rồi mới chép mã: sửa mã thì Docker dùng lại lớp thư viện, không phải cài lại.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .

# Không chạy bằng quyền root: lỡ có lỗ hổng thì kẻ tấn công cũng không sửa được mã trong container.
# Chỉ /data (nơi lưu bản ghi âm) là ghi được.
RUN install -d -o nobody /data
USER nobody
# Ứng dụng giữ kết nối rảnh 15 giây để dùng lại, uvicorn mặc định đóng sau 5 giây: lời gọi rơi đúng lúc đóng thì hỏng.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--timeout-keep-alive", "75"]
