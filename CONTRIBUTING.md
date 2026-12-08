# Đóng góp cho Dấu

## Báo lỗi gõ

Một lỗi gõ cần ba thứ: các phím đã gõ, chữ mong đợi và chữ thấy trên màn hình. Ghi thêm ứng dụng đang gõ (Ghostty, Safari, VS Code…) và phiên bản macOS.

Bạn tự thử lại được bằng `dau sim "<phím>"` (dấu `<` là xoá lùi). Nếu `dau sim` cũng ra chữ sai thì lỗi nằm ở lõi Telex. Nếu `dau sim` ra đúng mà ứng dụng vẫn sai, bạn bật `dau log on`, gõ lại rồi đính kèm những dòng liên quan trong `~/Library/Logs/Dau/keys.log`. Nhật ký có ghi chữ bạn gõ, nên hãy xem lại trước khi gửi, rồi chạy `dau log off` để xoá.

## Sửa mã

1. `swift test` phải qua trước và sau khi sửa.
2. Lỗi ở lõi Telex cần một test trong `Tests/DauEngineTests` tái hiện được lỗi trước khi sửa.
3. Lõi (`Sources/DauEngine`) không dùng AppKit, để chạy test được ở mọi nơi.
4. Mỗi commit là một thay đổi; tiêu đề ở thể mệnh lệnh, tiếng Anh, không quá 72 ký tự.
