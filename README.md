# TVUDID-QR (`UDID QR` for Apple TV)

Ứng dụng tvOS chuyên dụng đọc **UDID phần cứng** của Apple TV từ hồ sơ ký sideload (`embedded.mobileprovision`) và hiển thị **mã QR sắc nét** trên màn hình TV để điện thoại quét và sao chép UDID ngay lập tức.

> **Yêu cầu:** Apple TV HD / Apple TV 4K chạy **tvOS 16.0+**, cài bằng cách **sideload** qua **4AppleTV**, **Sideloadly** hoặc **Xcode** (bằng Apple ID miễn phí hoặc chứng chỉ Development / Ad Hoc).

---

## Tính năng chính

- **Đọc trực tiếp từ `embedded.mobileprovision` trong sandbox tvOS:** Không dùng private API, không cần jailbreak, không cần mạng.
- **Tạo mã QR độ tương phản cao (`CoreImage`):** Có khung trắng (quiet zone) và phóng to nearest-neighbor giúp camera iPhone/Android quét dễ dàng từ khoảng cách phòng khách.
- **2 chế độ nội dung QR (chuyển ngay bằng remote):**
  - `QR: Chỉ UDID` — chỉ chứa đúng chuỗi UDID để quét là copy dán ngay.
  - `QR: Kèm máy` — chứa `UDID`, `Model`, `tvOS` và `Team`.
- **Hỗ trợ đổi qua lại khi Apple ID có nhiều thiết bị:** Cảnh báo rõ khi `ProvisionedDevices` có nhiều hơn 1 UDID và cho chọn từng mục bằng Siri Remote.
- **Hỗ trợ tiêm trực tiếp từ `4AppleTV`:** Nếu công cụ ký ghi key `TVS_TARGET_UDID` (đã kiểm tra đúng định dạng hardware UDID 25 ký tự hoặc 40 hex) vào `Info.plist` trước khi ký, app sẽ ưu tiên hiển thị chính xác duy nhất UDID đó.
- **Song ngữ Việt / Anh (`VN` / `EN`)** chuyển đổi 1 chạm trên màn hình.

---

## Cách tải & sử dụng

1. Tải file **`TVUDID-QR.ipa`** mới nhất từ trang [**Releases**](../../releases/latest) *(hoặc thêm trực tiếp link kho GitHub này vào thư viện của **4AppleTV**)*.
2. Sideload `TVUDID-QR.ipa` lên Apple TV bằng **Apple ID miễn phí** (khuyên dùng tài khoản chỉ mới gắn 1 Apple TV để danh sách chỉ hiện duy nhất 1 UDID).
3. Mở **UDID QR** trên màn hình Apple TV và đưa camera iPhone/Android quét mã QR để nhận UDID.

> **Lưu ý:** Không ký bằng chứng chỉ Enterprise (`ProvisionsAllDevices = true`) vì Apple không đưa mảng `ProvisionedDevices` vào loại chứng chỉ đó.

---

## Build tự động trên GitHub Actions

Mỗi lần đẩy lên nhánh `main` hoặc gắn thẻ `v*`, workflow [`.github/workflows/build.yml`](.github/workflows/build.yml) chạy trên `macos-15`:
1. Chạy unit test Swift cho bộ phân tích `embedded.mobileprovision` & kiểm tra định dạng UDID (`Tests/UDIDExtractorTests.swift`).
2. Sinh project Xcode bằng `XcodeGen` (`project.yml`) và biên dịch `TVUDID-QR.app` (`appletvos`, `arm64`, unsigned Release).
3. Đóng gói `TVUDID-QR.ipa` + `SHA256SUMS.txt`, kiểm tra toàn vẹn cấu trúc IPA & kiến trúc `arm64`.
4. Xuất artifact và tự động tạo GitHub Release cho các thẻ `v*`.
