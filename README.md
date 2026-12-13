# Quét Tài Liệu

App quét giấy tờ cho **Android** và **iOS**, viết bằng Flutter. Chụp giấy tờ, app tự tìm viền, cắt và làm phẳng trang, làm trắng nền giấy, rồi xuất ra **PDF**. Có nhận dạng chữ (OCR) tiếng Việt có dấu và tiếng Anh để xuất ra **Word (.docx)**, **Excel (.xlsx)** và văn bản.

**Chạy offline hoàn toàn.** Mọi xử lý đều nằm trên máy, app không gửi ảnh hay tài liệu đi đâu. Bản Android còn gỡ hẳn quyền Internet.

## Tính năng

- **Quét bằng máy ảnh** hoặc **chọn ảnh có sẵn**, nhiều trang một lần.
  - iPhone: dùng máy quét VisionKit của Apple, tự bắt viền và tự chụp.
  - Android: dùng máy quét tài liệu ML Kit của Google (qua Google Play services), tự bắt viền, chỉnh góc. Máy không có Google Play services thì dùng khung cắt tay có sẵn trong thư viện.
- **Bộ lọc mỗi trang:** Gốc, Làm rõ (xoá bóng, giấy trắng, giữ màu), Xám, Đen trắng.
- Xoay trang, xoá trang, thêm trang, sắp xếp lại thứ tự trang, đổi tên tài liệu, tìm tài liệu.
- **Nhận dạng chữ** bằng ML Kit Text Recognition (bộ chữ Latin, có tiếng Việt), mô hình đóng gói sẵn trong app. Xem và sửa chữ đã nhận dạng, sao chép.
- **Xuất file** rồi chia sẻ qua bảng chia sẻ của máy (lưu vào Tệp, gửi Zalo, email…):
  - **PDF** theo khổ ảnh hoặc khổ A4. Nếu đã nhận dạng chữ, PDF có lớp chữ ẩn nằm đúng vị trí, nên tìm kiếm, bôi đen và sao chép được chữ.
  - **Word**: mỗi trang quét là một trang Word, chữ Times New Roman 13. Dùng bản chữ bạn đã sửa.
  - **Excel**: dựng lại bảng từ vị trí chữ trên trang (hàng theo độ cao, cột theo khoảng trống). Mỗi trang quét là một trang tính. Số như `1.500.000` hay `12,5` được ghi thành ô số để tính toán được; số điện thoại, mã có số 0 ở đầu giữ dạng chữ.
  - **Văn bản (.txt)**.
- Giao diện tiếng Việt, tự theo chế độ sáng/tối.

### Giới hạn

- Chữ viết tay nhận dạng kém, chữ in rõ thì tốt.
- Excel đoán bảng từ vị trí chữ, nên bảng có ô gộp phức tạp có thể bị lệch cột. Kiểm tra lại sau khi xuất.
- Chưa cắt lại được viền của trang đã quét. Muốn cắt lại thì xoá trang và quét lại.

## Cấu trúc mã

```
lib/
  main.dart                      khởi động, gọi máy quét của hệ điều hành
  models/document.dart           Tài liệu, Trang, Bộ lọc
  models/ocr.dart                Kết quả nhận dạng chữ (khối, dòng, từ, toạ độ)
  services/document_store.dart   lưu tài liệu và ảnh trong thư mục riêng của app
  services/image_filters.dart    bộ lọc ảnh (làm trắng nền, xám, đen trắng), xoay, thu nhỏ
  services/ocr_service.dart      nhận dạng chữ bằng ML Kit
  export/pdf_writer.dart         ghi PDF, kèm lớp chữ ẩn
  export/office_writer.dart      ghi Word (.docx) và Excel (.xlsx)
  export/table_builder.dart      dựng bảng từ vị trí chữ, đọc số kiểu Việt Nam
  state/app_state.dart           trạng thái app, quét, sửa, xuất file
  screens/                       màn hình Danh sách, Tài liệu, Trang, Chữ
assets/fonts/NotoSans-Regular.ttf  font cho lớp chữ PDF (giấy phép SIL OFL)
```

Thư viện chính: `cunning_document_scanner`, `google_mlkit_text_recognition`, `pdf`, `image`, `archive`, `share_plus`.

## Chạy thử trên máy

1. Cài Flutter bản stable: https://docs.flutter.dev/get-started/install
2. `flutter pub get`
3. `flutter test --exclude-tags screenshots`
4. `flutter run` (cần điện thoại thật để dùng máy quét và nhận dạng chữ; máy ảo iOS không có máy ảnh)

Tạo lại ảnh chụp màn hình: `flutter test test/screenshots_test.dart --update-goldens --tags screenshots`, rồi chép `test/screenshots/*.png` sang `store/appstore/`.

## Build và đăng app

- Android: mỗi lần đẩy mã lên nhánh `main`, GitHub tự build file `.apk` (cài thử) và `.aab` (đăng Google Play) ở tab Actions → **Build**. Cách tạo khoá ký và đăng Google Play giống app Nghe Nhạc (xem `GOOGLE_PLAY.md` của app đó), chỉ khác mã gói.
- iOS: xem [APP_STORE.md](APP_STORE.md). Build chạy trên máy Mac của GitHub (tab Actions → **iOS lên TestFlight**).
- Khai báo quyền riêng tư trên cả hai cửa hàng: **không thu thập dữ liệu**.

Mã gói (Bundle ID / applicationId): `com.cheetahmsu.quettailieu`.

© 2026 cheetahmsu
