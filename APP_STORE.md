# Đưa Quét Tài Liệu lên App Store: từng bước

Bạn đã làm các bước này cho Nghe Nhạc và Lịch Âm, nên lần này **không cần đăng ký lại tài khoản, không cần tạo khoá API mới**. Mọi bước làm được trên iPhone bằng Safari (bật "Yêu cầu trang web cho máy tính" nếu trang thiếu nút).

Tài liệu cửa hàng:
- `store/appstore/STORE_LISTING.md`: tên, phụ đề, mô tả, từ khoá, ghi chú cho người duyệt.
- `store/appstore/*.png`: 5 ảnh chụp màn hình iPhone 6,3 inch (1206 × 2622).
- Trang hỗ trợ và chính sách quyền riêng tư nằm trong thư mục `docs/`, đăng bằng GitHub Pages (bước 1).

Mã gói của app: **`com.cheetahmsu.quettailieu`**.

## Bước 1. Bật GitHub Pages (trang hỗ trợ và chính sách quyền riêng tư)

1. Mở https://github.com/cheetahmsu/read-documents-pdf/settings/pages
2. Source: **Deploy from a branch**. Branch: **main**, thư mục **/docs** → **Save**.
3. Sau 1–2 phút, kiểm tra https://cheetahmsu.github.io/read-documents-pdf/privacy.html mở được.

Lưu ý: khi chuyển kho về riêng tư sau này, GitHub Pages chỉ còn chạy nếu tài khoản có gói trả phí. Nếu trang chính sách mất, Apple có thể nhắc ở lần duyệt sau. Khi đó mình sẽ chuyển trang sang chỗ khác.

## Bước 2. Đăng ký mã gói (Bundle ID)

1. Mở https://developer.apple.com/account/resources/identifiers → nút **+** → **App IDs** → **Continue** → **App** → **Continue**.
2. Description: `Quet Tai Lieu`. Bundle ID: chọn **Explicit**, điền `com.cheetahmsu.quettailieu`.
3. Không cần tích Capability nào. Bấm **Continue → Register**.

## Bước 3. Tạo app trên App Store Connect

1. Mở https://appstoreconnect.apple.com → **Ứng dụng** → **+** → **Ứng dụng mới**.
2. Nền tảng: **iOS**. Tên: `Quét Tài Liệu: PDF Word Excel` (nếu bị trùng, thử tên dự phòng trong `STORE_LISTING.md`). Ngôn ngữ chính: **Tiếng Việt**. Bundle ID: chọn `com.cheetahmsu.quettailieu`. SKU: `quettailieu001`. Quyền truy cập người dùng: **Toàn quyền**.

## Bước 4. Thêm 4 secret vào kho GitHub của app

Dùng lại đúng 4 giá trị đã nhập cho kho `nghe-nhac` và `lich-am` (GitHub không cho xem lại secret, nên lấy từ chỗ bạn đã lưu: Team ID, Key ID, Issuer ID và nội dung file `.p8`).

1. Mở https://github.com/cheetahmsu/read-documents-pdf/settings/secrets/actions → **New repository secret**, tạo lần lượt:

   | Tên | Giá trị |
   |---|---|
   | `APPLE_TEAM_ID` | Team ID |
   | `ASC_KEY_ID` | Key ID |
   | `ASC_ISSUER_ID` | Issuer ID |
   | `ASC_KEY_P8` | toàn bộ nội dung file .p8 (cả dòng BEGIN/END) |

   Kho đang công khai nhưng secret vẫn được giữ kín: người ngoài không xem được, và các lần chạy từ kho khác (fork) không dùng được.

   Nếu không còn file `.p8`: App Store Connect → **Người dùng và quyền truy cập → Tích hợp → App Store Connect API** → **+** tạo khoá mới (vai trò **Admin**), tải file về và dùng khoá mới này.

## Bước 5. Chạy build lên TestFlight

1. Mở https://github.com/cheetahmsu/read-documents-pdf/actions → **iOS lên TestFlight** → **Run workflow** → **Run workflow**.
2. Chờ khoảng 15–25 phút. Dấu tích xanh là xong. Nếu đỏ, gửi mình link lần chạy để mình sửa.
3. App Store Connect cần thêm 10–30 phút để xử lý bản build. Bản build sẽ hiện ở tab **TestFlight**.

## Bước 6. Cài thử bằng TestFlight

1. TestFlight → **Thử nghiệm nội bộ** → thêm chính bạn vào nhóm.
2. Mở app **TestFlight** trên iPhone và cài **Quét Tài Liệu**.
3. Thử: quét 2–3 trang giấy có chữ, đổi bộ lọc, bấm nút chữ để nhận dạng, rồi xuất PDF, Word, Excel và mở thử các file đó.

## Bước 7. Điền trang cửa hàng và gửi duyệt

Trong App Store Connect → app → phiên bản **1.0**:
1. **Ảnh chụp màn hình**: tải 5 ảnh trong `store/appstore/` vào ô **iPhone 6,3"**. (Trên GitHub, mở từng ảnh → nút tải xuống → lưu vào Ảnh.)
2. **Văn bản quảng bá, Mô tả, Từ khoá, URL hỗ trợ**: chép từ `STORE_LISTING.md`.
3. **Bản build**: bấm **+** chọn bản build đã lên TestFlight.
4. **Thông tin chung của app**: danh mục **Năng suất**, danh mục phụ **Kinh doanh**, xếp hạng tuổi (trả lời "Không" cho tất cả → 4+), bản quyền `2026 cheetahmsu`.
5. **Quyền riêng tư của app**: URL chính sách `https://cheetahmsu.github.io/read-documents-pdf/privacy.html`; phần thu thập dữ liệu chọn **Không, chúng tôi không thu thập dữ liệu từ app này** → **Xuất bản**.
6. **Giá và khả năng cung cấp**: **Miễn phí**; chọn quốc gia (Việt Nam hoặc tất cả).
7. **Thông tin duyệt app**: bỏ chọn "Cần đăng nhập", dán ghi chú tiếng Anh trong `STORE_LISTING.md`, điền email cheetahmsu@gmail.com.
8. Nếu được hỏi về **DSA của EU (trader status)**: chọn **không phải thương nhân**, như các app trước.
9. Bấm **Thêm để duyệt → Gửi để duyệt**. Apple thường trả lời trong 1–2 ngày.

Nếu bị từ chối, chép nguyên văn thư của Apple gửi mình.

## Sau khi app lên App Store

Chuyển kho về riêng tư: https://github.com/cheetahmsu/read-documents-pdf/settings → kéo xuống cuối, **Change repository visibility** → **Make private**.

## Cập nhật bản sau

Sửa `version: 1.0.0+1` trong `pubspec.yaml` (ví dụ `1.0.1`), đẩy mã lên GitHub, chạy lại **iOS lên TestFlight**. Số build tự tăng theo lần chạy.
