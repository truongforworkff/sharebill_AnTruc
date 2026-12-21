# sharebill_AnTruc

**Chung** — ứng dụng Flutter thử nghiệm và bản thiết kế mobile cho ứng dụng chia bill, công nợ và quỹ nhóm.

## Tài liệu và giao diện

- [FRS hiện tại (Markdown)](docs/FRS.md)
- [FRS 0.4 lưu trữ (Word)](docs/Share_Bill_FRS_v0.4.docx)
- [Giao diện HTML độc lập](frontend/Chung-Mobile.html) — tải về và mở bằng trình duyệt.
- [Gói giao diện](Chung-Mobile-Prototype.zip)
- [Hướng dẫn dùng bản mẫu](frontend/HUONG-DAN.txt)

FRS hiện tại là 0.9, bổ sung chia đều/nhập tiền từng người; từ 0.8: tiền cộng dồn từng người hiển thị ngay trong nhóm, quỹ tùy chọn theo nhóm; giữ chat riêng từ 0.7. Từ bản 0.6: trang chủ là danh sách nhóm, nút Tạo nhóm ở giữa thanh điều hướng; giữ yêu cầu tự đọc ảnh và tính chia ngay của bản 0.5. Bản Word 0.4 là tài liệu lưu trữ trước thay đổi OCR. FRS 0.4 bổ sung hai luồng mời: link riêng gắn với hồ sơ thành viên cho xem nhóm không cần tài khoản; link chung cần trưởng nhóm duyệt vào hồ sơ cũ hoặc thêm thành viên mới. Đăng ký sau giữ nguyên hồ sơ và công nợ. Không ghép theo tên.

## Chạy giao diện

```bash
python3 -m http.server 4173 --bind 127.0.0.1 --directory frontend
```

Mở http://localhost:4173/. Trang chủ hiển thị danh sách nhóm; nút **Tạo nhóm** ở giữa thanh dưới mở form tạo nhóm. Chọn nhóm → Tổng quan → Cả nhóm, thử Link riêng cạnh Chi, Link chung và Chờ duyệt. Các nút “mô phỏng” cho phép thử vai trò người nhận/trưởng nhóm trong cùng tab.

## Kiểm tra logic

```bash
node --test frontend/tests/*.test.cjs
```

## Giới hạn

Đây là prototype HTML/CSS/JavaScript với dữ liệu mẫu trong bộ nhớ. Reload đặt lại dữ liệu. Chưa có đăng nhập thật, backend phân quyền, đồng bộ, link mời liên thiết bị, OCR hoặc kết nối ngân hàng. Không dùng cho tiền hoặc thông tin cá nhân thật. Link riêng thực tế là quyền đọc và cần kiểm tra/thu hồi trên server; người được chuyển tiếp link có thể xem.

Sổ tiền mẫu dùng chỉ số thành viên cố định và chỉ thêm người cuối danh sách; khi triển khai backend phải dùng Membership ID bất biến. Quy tắc xác thực, đồng thời và phân quyền phía server trong FRS chưa được triển khai bằng frontend.

Motion dùng hướng dẫn Animate UI qua CSS. Xem [thông báo giấy phép](frontend/ANIMATE-UI-NOTICES.txt).


## Flutter (Dart)

Mã ứng dụng tại `lib/`, kiểm thử tại `test/`. Có lưu dữ liệu cục bộ trên thiết bị (Sembast) và IndexedDB khi chạy web.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --debug
flutter build web
```

Build iOS cần macOS/Xcode và cấu hình signing của chủ dự án. Android cần Android SDK/JDK theo `flutter doctor`.

Hướng dẫn cài APK và chạy iPhone: [Build mobile](docs/BUILD-MOBILE.md).

Bản Flutter có tạo/chuyển nhóm, nhập bill và ảnh, chia đều hoặc nhập phần tiền nguyên VND từng người, quỹ, khoản ứng/hoàn, trả nợ từng phần và xác nhận, hai tổng nợ/thu, tổng hợp theo người xuyên nhóm, lời mời/nhận hồ sơ/duyệt, chốt kỳ, biểu quyết tần suất kỳ, phản hồi và hộp thư nhắc tiền cục bộ. Menu đổi vai dùng để thử các bên trên một máy, không phải đăng nhập hay phân quyền vận hành.

Chưa triển khai backend, mời thật qua Internet, xác thực ngân hàng, push notification, lựa chọn bù trừ toàn nhóm trong Flutter và sửa lịch sử giao dịch tùy ý. Đăng ký trong luồng mời là mô phỏng liên kết tài khoản; không dùng dữ liệu thật. Quy tắc bắt buộc còn lại được giữ trong FRS, không được coi là đã hoàn thành chỉ vì có giao diện.

### Kiểm chứng bản Flutter

Đã kiểm tra 54 test logic, đọc tiền từ ảnh, lưu trữ và màn hình mobile 320–440 px, ngang và bàn phím giả lập; Dart analyzer không có lỗi/cảnh báo. Bản web release đã build thành công trước đó; thay đổi công nợ và form Thêm bill mới nhất đã cập nhật HTML và mã Flutter, chưa build lại bản release. Môi trường kiểm tra: Flutter 3.47.9, Dart 3.13.7. Đã build thành công APK Android 0.3.0 release cho ARM32, ARM64 và x86_64; đã xác minh chữ ký, toàn vẹn ZIP và căn chỉnh ZIP 16 KB. APK dùng khóa debug để cài thử. Chưa kiểm thử trên điện thoại thật; iOS chưa build vì môi trường hiện tại là Linux, không có Xcode.

### Chat nhóm (17/12/2026)

Chọn nhóm → **Chat**. Gửi tin văn bản/emoji, xem người gửi và thời gian; đổi vai thử nghiệm để xem tin hai chiều. Khách có link riêng chỉ đọc chat, link chung chưa duyệt không có quyền xem. Tin rỗng/quá 2.000 ký tự bị chặn, lưu lỗi giữ nội dung để thử lại, gửi lặp cùng mã không nhân đôi.

HTML giữ tin và bản nháp riêng từng nhóm trong phiên; tải lại sẽ xóa dữ liệu mẫu. Flutter lưu tin trên thiết bị, dữ liệu nhóm cũ vẫn mở được. Chat không thay đổi bill/công nợ. **Chưa nhắn giữa nhiều máy:** chưa có backend đồng bộ, thông báo đẩy hoặc xác nhận đã đọc. APK/iOS cũ chưa chứa màn chat mới.

### Điều hướng mới (17/12/2026)

- Mở app vào danh sách nhóm, kể cả khi đã xem một nhóm ở lần dùng trước.
- Nút Tạo nhóm ở giữa thanh dưới; bên trái là Nhóm, bên phải là Với từng người.
- Chạm nhóm mở Chat / Tổng quan / Hoạt động; chỉ nhóm bật quỹ mới có mục Quỹ. Ngay dưới Thêm bill là danh sách gọn theo phong cách Apple: tên và công nợ với bạn dạng −200.000vnd (đỏ: bạn trả người đó) / 200.000vnd (xanh lá: người đó trả bạn, không dấu +); riêng hàng của bạn giữ hai tổng Cần thu/Cần trả với nhãn nhỏ màu đen bên trái số tiền, không nền, số tiền riêng của bạn màu xanh dương, chạm để xem chi tiết; không còn tab Công nợ riêng.
- Nhóm vừa tạo có sổ rỗng; lựa chọn Dùng quỹ chung mặc định tắt (bật thì hiện quỹ dù còn 0đ); hủy form không thêm nhóm. Flutter lưu trên thiết bị, HTML giữ trong phiên.
- Thay đổi đã cập nhật mã Flutter và bản HTML; APK 0.3.0 đã phát hành trước đó chưa chứa điều hướng mới.

### Bổ sung ở bản 0.2

- **Nhóm của tôi:** xem số thành viên, vai trò, tổng nợ, tổng cần thu và quỹ khả dụng của từng nhóm; chạm để chuyển nhóm. Khi đổi nhóm giữ đúng tài khoản đang xem nếu tài khoản có trong nhóm.
- **Giải thích số dư (FR15):** vào nhóm → mở thành viên → Vì sao có số tiền này; lọc theo một người hoặc cả nhóm. Mỗi dòng có khoản tăng/giảm, số dư lũy kế và bill/chứng từ gốc. Quỹ, khoản chưa xác nhận, bị từ chối và đã đảo không được cộng vào công nợ. Hai tổng nợ/thu vẫn giữ riêng.
- **Ngày và ghi chú bill (FR03):** nhập ngày phát sinh không ở tương lai, ghi chú tối đa 500 ký tự; lưu cùng chứng từ, giữ khi xác nhận và xem được qua link khách mô phỏng. Ngày dùng để tra cứu; bill nhập muộn được ghi nhận vào kỳ hiện tại, không sửa snapshot kỳ cũ. Dữ liệu phiên bản trước vẫn đọc được.

Bản này tiếp tục hoàn thiện ứng dụng cục bộ. Phần FR15 giải thích giao dịch đã có; đề xuất thanh toán qua bù trừ toàn nhóm vẫn chưa được triển khai. Backend, xác thực tài khoản, phân quyền và đồng bộ nhiều thiết bị chưa hoàn thành.

### Bộ sticker thông báo

Chạm chuông ở đầu màn hình → **Bộ sticker** để xem sáu mẫu: nhắc thanh toán, đã nhận tiền, nộp quỹ, chốt kỳ, chờ xác nhận và kiểm tra bill. Nét viền tím, màu pastel và biểu cảm vui; vẽ vector trực tiếp bằng Flutter nên không tải ảnh hoặc font emoji bên ngoài.

Hộp thư và phần nhắc tiền dùng cùng thẻ thông báo. Nội dung nghiệp vụ được giữ nguyên; thông báo cũ nhận đúng icon qua mã sự kiện. Mẫu thiết kế luôn ghi “MẪU MINH HỌA”, không tạo giao dịch hoặc thông báo thanh toán giả. Chưa thay đổi icon push của hệ điều hành vì app chưa tích hợp push notification.

### Bổ sung ở bản 0.3

Vào nhóm → Thêm khoản chi → **Chọn ảnh bill · Tự chia tiền**. App đọc tổng VND, tự điền tiền và tính phần chia theo người đang chọn. Sửa người/nguồn tiền nếu cần rồi chốt. Tổng mơ hồ được đưa thành các lựa chọn, không tự lấy con số lớn nhất. Đọc lỗi vẫn giữ ảnh và cho nhập tay; kết quả đến muộn không ghi đè số vừa sửa.

- Android: Google ML Kit Latin, mô hình đóng gói cùng APK để đọc offline.
- iOS: Apple Vision có sẵn trên hệ điều hành; cần xác nhận bằng build/test trên Mac và iPhone.
- Flutter web: Tesseract.js 6.0.1 chạy trong trình duyệt, tải engine/model từ jsDelivr và Project Naptha khi cần. Cần mạng cho lần đọc đầu; ảnh không gửi tới máy chủ OCR.

Đọc ảnh không xác thực ngân hàng và không tự biết ai tham gia/người trả. Bill đủ nhóm áp dụng quỹ nếu nhóm bật quỹ; nhóm không quỹ luôn chia cá nhân; ảnh trả nợ/nộp quỹ dùng luồng xác nhận riêng. Bản HTML độc lập ở frontend chưa có OCR.

Sửa quỹ thiếu: chọn một thành viên trả trước vẫn lưu được bill đủ nhóm; quỹ ghi khoản cần hoàn, không giảm tiền thực có. Phần thiếu được hiển thị rõ. Chỉ chi trực tiếp từ quỹ/hoàn ứng mới bị chặn khi không đủ tiền.

### Tiền từng người và quỹ tùy chọn (21/12/2026)

Mở nhóm là thấy công nợ cộng dồn giữa bạn và từng thành viên, không lẫn nợ của họ với người khác. Hàng của bạn giữ riêng tổng cần trả/cần thu sau đối trừ từng cặp, chỉ trừ thanh toán đã xác nhận; chạm tên xem chi tiết của đúng cặp người. Số tiền ghi đầy đủ bằng vnd; 0Đ là không còn công nợ. Nhóm Ăn trưa văn phòng minh họa không dùng quỹ. Tạo nhóm có lựa chọn Dùng quỹ chung; Flutter lưu lựa chọn, nhóm cũ thiếu trường cấu hình giữ quy tắc quỹ cũ. Thay đổi này chưa có trong APK/iOS đã phát hành.

### Chia bill theo số tiền từng người (21/12/2026)

Trong nhóm, nút **Thêm bill** nằm ngay dưới các mục nội dung. Nhập tổng → chọn người → chọn **Chia đều** hoặc **Nhập tiền từng người**. Ví dụ nước 135.000đ: Bạn 30.000đ, Huy 45.000đ, Bình 60.000đ. Tổng chưa khớp sẽ không lưu; số tiền đã nhập vẫn được giữ. Phần chia lưu cùng bill, dùng nhất quán cho công nợ cộng dồn, lịch sử, bảng kê, khách xem và thanh toán. Nhóm có quỹ/đủ người vẫn áp dụng quy tắc quỹ. OCR chỉ đọc tổng, chưa tự tách món hoặc biết ai gọi món. Chưa build APK/iOS mới cho thay đổi này.

Người tạo nhóm là người trả trước mặc định cho khoản chia cá nhân, kể cả khi thành viên khác nhập bill. Có thể đổi từng bill. Nhiều buổi cộng dồn thành số phải thu từ từng người; trả đủ hiện **0Đ**, trả một phần chỉ trừ sau xác nhận. Nhóm có quỹ vẫn giữ quy tắc quỹ.

Ba nhóm mẫu HTML/Flutter đều minh họa Bạn ứng tiền và cần thu của tất cả thành viên còn lại: nhóm bạn **2.100.000đ**, văn phòng **750.000đ**, Đà Lạt **1.360.000đ**. Tổng nợ của Bạn là 0đ. Các bill chia cá nhân trong nhóm bật quỹ chỉ có một phần thành viên tham gia, nên vẫn tuân thủ quy tắc quỹ. Tải lại HTML để xem mẫu mới; Flutter dùng mẫu mới khi tạo nhóm mẫu mới, không ghi đè nhóm đã lưu.

### Giao diện tinh gọn (21/12/2026)

Các màn nhóm, công nợ, bill, quỹ, chat và thông báo dùng nền xám nhạt, danh sách trắng và thao tác chính màu xanh. Bỏ slogan, nhãn lặp, badge trang trí và hướng dẫn thao tác hiển nhiên. Giữ thông tin chờ xác nhận, lỗi, nhãn nhập liệu và trạng thái bản thử nghiệm tại nơi liên quan. Công nợ từng người dùng số VND có dấu theo góc nhìn của bạn; Cần thu/Cần trả nằm bên trái số tiền, chữ nhỏ màu đen, không nền. Số tiền của chính bạn dùng xanh dương; các thành viên khác giữ âm đỏ/dương xanh lá. Form Thêm bill có số tiền lớn, nút thêm ảnh dạng viên bo tròn, tách khỏi ô tên, có xem trước/đổi/bỏ, thanh Chia đều/Tự nhập và chọn người gọn. Flutter gộp ngày/ghi chú vào Thêm chi tiết, phần chia chi tiết mở khi cần. Đã cập nhật bản HTML và mã Flutter; chưa build APK/iOS mới.

### Form trên màn hình iPhone (21/12/2026)

HTML tách vùng nội dung cuộn và thanh thao tác cố định cho Thêm bill, xem lại, Tạo nhóm, Nộp quỹ và Trả nợ. Flutter dùng cùng bố cục tránh vùng hệ thống cho ba màn nhập liệu chính. Tên dài và phần tiền chia tay co giãn theo chiều rộng; chọn người có vùng chạm tối thiểu 44 px. Không khóa phóng to trang.

Đã kiểm tra bằng trình duyệt ở chiều rộng 320, 375, 390, 393, 402, 414, 428, 430 và 440 px; màn ngang 844×390; vùng còn lại 320×300 khi nhập liệu. Widget test bổ sung nhóm 10 người/tên dài, tiền 100.000.000đ, chữ 200%, vùng an toàn và bàn phím giả lập. Cần kiểm tra bổ sung Safari và bàn phím trên iPhone thật trước phát hành; chưa tạo APK/IPA mới.

Web dùng [VisualViewport](https://developer.mozilla.org/en-US/docs/Web/API/VisualViewport) để căn sheet theo vùng đang nhìn thấy khi bàn phím mở, kết hợp [safe-area qua env()](https://developer.mozilla.org/en-US/docs/Web/CSS/env). Kiểm tra logic bàn phím/pan/zoom nằm trong `frontend/tests/viewport.test.cjs`.

### Nút ảnh và focus khi chạm (21/12/2026)

Nút ảnh dùng nền xanh nhạt, biểu tượng ảnh kèm dấu cộng, vùng chạm tối thiểu 44px; Flutter dùng CupertinoButton, có phản hồi khi nhấn và khóa đổi/bỏ ảnh trong lúc đọc. Web không để lại khung viền khi bấm/chạm ô nhập, chip hay nút; Tab/Shift+Tab và phím mũi tên vẫn hiện focus rõ. Giữ nguyên con trỏ nhập, tên truy cập và thông báo lỗi. Đã kiểm tra trên trình duyệt và widget test; chưa kiểm tra Safari/iPhone thật.
