# PB-28: năm mẫu tính tay độ trôi chảy

Để kiểm tiêu chí "tốc độ nói và số lần ngừng dài khớp khi kiểm tra tay 5 mẫu". Mỗi mẫu cho sẵn lúc bắt đầu và kết thúc của từng từ (giây). Bạn tự tính bằng máy tính bỏ túi rồi so với dòng "Máy chủ tính".

Năm mẫu này cũng nằm trong `backend/tests/test_analysis.py` mục 8, chạy bằng `python backend/tests/test_analysis.py`.

## Cách tính

- **Tốc độ nói** = số từ ÷ (lúc hết từ cuối − lúc bắt đầu từ đầu) × 60, làm tròn tới số nguyên. Câu dưới 5 từ thì để trống.
- **Khoảng trống** sau một từ = lúc bắt đầu từ sau − lúc hết từ này. Từ 1,00 giây trở lên là **một lần ngừng dài**.

## Mẫu 1. Nói đều, không ngừng

Số liệu tự đặt: 12 từ, mỗi từ nửa giây, nói liền nhau.

| Từ thứ | Bắt đầu | Kết thúc | Khoảng trống tới từ sau |
|---|---|---|---|
| 1 | 0,00 | 0,50 | 0,00 |
| 2 | 0,50 | 1,00 | 0,00 |
| 3 | 1,00 | 1,50 | 0,00 |
| 4 | 1,50 | 2,00 | 0,00 |
| 5 | 2,00 | 2,50 | 0,00 |
| 6 | 2,50 | 3,00 | 0,00 |
| 7 | 3,00 | 3,50 | 0,00 |
| 8 | 3,50 | 4,00 | 0,00 |
| 9 | 4,00 | 4,50 | 0,00 |
| 10 | 4,50 | 5,00 | 0,00 |
| 11 | 5,00 | 5,50 | 0,00 |
| 12 | 5,50 | 6,00 | – |

- Tính tay tốc độ: 12 ÷ (6,00 − 0,00) × 60 = 12 ÷ 6,00 × 60 = 120,00, làm tròn 120 từ/phút.
- Đếm tay ngừng dài: không có khoảng trống nào, nên có 0 lần.
- **Máy chủ tính:** 120 từ/phút, 0 lần ngừng dài.

## Mẫu 2. Có một lần ngừng 3 giây

Số liệu tự đặt: 3 từ, ngừng 3 giây, 3 từ.

| Từ thứ | Bắt đầu | Kết thúc | Khoảng trống tới từ sau |
|---|---|---|---|
| 1 | 0,00 | 0,50 | 0,00 |
| 2 | 0,50 | 1,00 | 0,00 |
| 3 | 1,00 | 1,50 | 3,00 ← ngừng dài |
| 4 | 4,50 | 5,00 | 0,00 |
| 5 | 5,00 | 5,50 | 0,00 |
| 6 | 5,50 | 6,00 | – |

- Tính tay tốc độ: 6 ÷ (6,00 − 0,00) × 60 = 6 ÷ 6,00 × 60 = 60,00, làm tròn 60 từ/phút.
- Đếm tay ngừng dài: các khoảng trống là 3,00, nên có 1 lần.
- **Máy chủ tính:** 60 từ/phút, 1 lần ngừng dài.

## Mẫu 3. Mốc thời gian thật của Whisper, câu ngắn

Whisper trả về cho câu "Yes, I have reservation for two people. At 7." đọc bằng giọng máy, có chèn 1,5 giây lặng trước "At".

| Từ thứ | Từ | Bắt đầu | Kết thúc | Khoảng trống tới từ sau |
|---|---|---|---|---|
| 1 | Yes, | 0,10 | 0,66 | 0,00 |
| 2 | I | 0,66 | 1,00 | 0,00 |
| 3 | have | 1,00 | 1,22 | 0,00 |
| 4 | reservation | 1,22 | 1,60 | 0,00 |
| 5 | for | 1,60 | 2,08 | 0,00 |
| 6 | two | 2,08 | 2,30 | 0,00 |
| 7 | people. | 2,30 | 2,94 | 1,34 ← ngừng dài |
| 8 | At | 4,28 | 4,48 | 0,00 |
| 9 | 7. | 4,48 | 4,80 | – |

- Tính tay tốc độ: 9 ÷ (4,80 − 0,10) × 60 = 9 ÷ 4,70 × 60 = 114,89, làm tròn 115 từ/phút.
- Đếm tay ngừng dài: các khoảng trống là 1,34, nên có 1 lần.
- **Máy chủ tính:** 115 từ/phút, 1 lần ngừng dài.

## Mẫu 4. Mốc thời gian thật của Whisper, câu dài

Whisper trả về cho một câu 23 từ đọc bằng giọng máy, có chèn bốn khoảng lặng dài ngắn khác nhau.

| Từ thứ | Bắt đầu | Kết thúc | Khoảng trống tới từ sau |
|---|---|---|---|
| 1 | 0,02 | 0,22 | 0,00 |
| 2 | 0,22 | 0,36 | 0,00 |
| 3 | 0,36 | 0,78 | 0,00 |
| 4 | 0,78 | 1,16 | 0,00 |
| 5 | 1,16 | 1,44 | 0,00 |
| 6 | 1,44 | 1,68 | 0,00 |
| 7 | 1,68 | 2,24 | 0,00 |
| 8 | 2,24 | 2,70 | 0,00 |
| 9 | 2,70 | 2,88 | 0,00 |
| 10 | 2,88 | 3,60 | 0,48 |
| 11 | 4,08 | 4,40 | 0,00 |
| 12 | 4,40 | 4,62 | 0,00 |
| 13 | 4,62 | 5,26 | 0,84 |
| 14 | 6,10 | 6,36 | 0,00 |
| 15 | 6,36 | 6,54 | 0,00 |
| 16 | 6,54 | 7,12 | 1,18 ← ngừng dài |
| 17 | 8,30 | 8,50 | 0,00 |
| 18 | 8,50 | 8,78 | 0,00 |
| 19 | 8,78 | 9,22 | 1,88 ← ngừng dài |
| 20 | 11,10 | 11,26 | 0,00 |
| 21 | 11,26 | 11,44 | 0,00 |
| 22 | 11,44 | 11,76 | 0,00 |
| 23 | 11,76 | 12,54 | – |

- Tính tay tốc độ: 23 ÷ (12,54 − 0,02) × 60 = 23 ÷ 12,52 × 60 = 110,22, làm tròn 110 từ/phút.
- Đếm tay ngừng dài: các khoảng trống là 0,48 / 0,84 / 1,18 / 1,88, nên có 2 lần.
- **Máy chủ tính:** 110 từ/phút, 2 lần ngừng dài.

## Mẫu 5. Im lặng trước khi nói, và khoảng trống sát ngưỡng

Số liệu tự đặt: im lặng 1 giây rồi mới nói; hai khoảng trống dài đúng 1,00 giây và 0,98 giây.

| Từ thứ | Bắt đầu | Kết thúc | Khoảng trống tới từ sau |
|---|---|---|---|
| 1 | 1,00 | 1,30 | 1,00 ← ngừng dài |
| 2 | 2,30 | 2,50 | 0,98 |
| 3 | 3,48 | 3,70 | 0,00 |
| 4 | 3,70 | 4,00 | 0,00 |
| 5 | 4,00 | 4,20 | – |

- Tính tay tốc độ: 5 ÷ (4,20 − 1,00) × 60 = 5 ÷ 3,20 × 60 = 93,75, làm tròn 94 từ/phút.
- Đếm tay ngừng dài: các khoảng trống là 1,00 / 0,98, nên có 1 lần.
- **Máy chủ tính:** 94 từ/phút, 1 lần ngừng dài.

## Phiếu kiểm

| Mẫu | Máy chủ: từ/phút | Máy chủ: ngừng dài | Sinh viên tính: từ/phút | Sinh viên đếm: ngừng dài | Khớp |
|---|---|---|---|---|---|
| 1 | 120 | 0 | | | |
| 2 | 60 | 1 | | | |
| 3 | 115 | 1 | | | |
| 4 | 110 | 2 | | | |
| 5 | 94 | 1 | | | |

Chưa kiểm được ở đây: ngưỡng 1,0 giây với giọng người Việt thật (để ở PB-52).
