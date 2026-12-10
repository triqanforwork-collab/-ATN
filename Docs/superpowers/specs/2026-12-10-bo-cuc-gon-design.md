# Thiết kế lại bố cục gọn cho app người học WeeSay

Ngày: 10/12/2026 · Sinh viên duyệt: cách 1, phạm vi 6 màn.

## Mục đích

Bố cục hiện tại rời rạc: mỗi dòng là một widget riêng, hai thẻ gợi ý nặng ngang nhau, danh sách thẻ dài. Sinh viên muốn gom các mục liên quan vào khối bo góc lồng nhau, học cách sắp xếp từ 6 ảnh mẫu (app flashcard nền tối), nhưng **màu, linh vật và tinh thần giữ theo** `prototype/app/assets/references/WS Cat Mascot Login Concept Board.png`.

## Mục tiêu / không làm / tránh

- Làm: khối nhóm, thẻ chính có linh vật, viên thông số, tab viên thuốc, thanh điều hướng nổi; thang chữ 6 bậc trong theme.
- Không làm: màn hội thoại, cụm xác thực, khảo sát (đã gọn hoặc vừa sửa); chế độ tối; XP (đồ án không có điểm kinh nghiệm).
- Tránh: sao chép ảnh mẫu (nền tối, màu nâu/xanh dương, mèo mướp); làm vỡ độ tương phản đã sửa ở lần rà soát.

## Cách làm đã chọn

1. **Widget chung trước rồi áp vào từng màn** (chọn): đồng bộ, dễ đưa lên Figma.
2. Sửa thẳng từng màn: nhanh nhưng lệch nhau.
3. Figma trước: bị chặn vì hết lượt MCP hôm nay; làm ngày 11/12/2026.

## Thiết kế

- `SectionGroup` + `GroupTile` (khối mint `#EAF8ED` bo 20, dòng có ô biểu tượng trắng), `HeroCard` (nền `heroMint`, nhãn viết hoa, tiêu đề lớn, linh vật tĩnh bên phải), `StatPill`, `PillTabs`, `ScreenHeader`, thanh điều hướng nổi trong `main_shell.dart`.
- Màn áp dụng: Hồ sơ, Trang chủ, Lộ trình, Lịch sử, Chi tiết tình huống (nút "Bắt đầu" ghim đáy), Tổng kết (thẻ chính có điểm trung bình).
- Quyết định của Claude: linh vật trong thẻ dùng ảnh tĩnh `weesay_mark_512.png` vì linh vật động chạy animation liên tục làm `pumpAndSettle` trong test không dừng.
