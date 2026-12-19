# RE:CONNECT
Nền tảng chia sẻ và chuyển giao phụ kiện điện tử của SOLIVANE, dành cho cộng đồng sinh viên VKU.

## Vận hành
- Shared Access: danh mục đã QC → yêu cầu → duyệt và giữ món → xác nhận nhận → hoàn trả thực tế → chờ QC → kiểm tra và lưu thông lại.
- Direct Match: nhu cầu → ghép phụ kiện tương thích do quản trị kiểm tra → người nhận xác nhận → quản trị xác nhận bàn giao và quyền chuyển giao → follow-up vào ngày 7, 30.
- Quản trị: /admin. Quyền quản trị chỉ được cấp sau xác thực email và có trong danh sách nhân sự riêng ở DB. Không gắn email quản trị trong client.
- Không có dữ liệu giả. Thống kê dựa trên các giao dịch thực tế; không quy đổi CO2.
- Điểm giao nhận được cung cấp riêng trong giao dịch được duyệt.

## Kỹ thuật
Next.js, TypeScript, Supabase Auth, Postgres, RLS, Storage; hosting Vercel. Dùng publishable key ở client, tuyệt đối không đưa service_role / secret key vào GitHub hoặc trình duyệt.
1. npm ci
2. Sao chép .env.example thành .env.local, điền project URL và publishable key.
3. npm run dev (hoặc npm run build và npm start).
4. Migration trong supabase/migrations thiết lập schema mới; không chạy lại trên project đã được migration. Cấp quyền nhân sự từ SQL Editor khi đã xác minh email (private.staff_emails).
5. Vercel: dự án Next.js, biến môi trường NEXT_PUBLIC_SUPABASE_URL và NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY cho production.
6. Supabase Auth: Site URL = https://reconnect-ecru.vercel.app; thêm Redirect URL https://reconnect-ecru.vercel.app/account. Bật Google provider bằng OAuth Client ID và Client Secret từ Google Cloud (Web application). Google Authorized redirect URI: https://lzepbunjtjuliouovrdg.supabase.co/auth/v1/callback. Đưa consent screen ra Production (External, chỉ dùng openid/email/profile), không commit Client Secret. Trước khi công bố phải kiểm tra đăng nhập Google bằng tài khoản quản trị và một tài khoản sinh viên thực. Không cần SMTP cho đăng nhập OAuth.
7. Nhân sự đăng nhập, bổ sung kho thật, kiểm tra QC, kiểm thử bàn giao thực tế và hướng dẫn đội vận hành trước khi công bố.
8. Follow-up hiển thị trong tài khoản theo hạn 7/30 ngày; chưa có email nhắc tự động.

## Danh mục minh họa
Trang `/sample` cung cấp 12 mô tả phụ kiện và ảnh minh họa (6 Shared Access, 6 Direct Match), với bộ lọc theo tuyến, nhóm phụ kiện, trạng thái mẫu và tìm kiếm. Nguồn dữ liệu nằm ở `app/sample-catalog.tsx`, ảnh ở `public/samples/`. Kho mẫu chỉ đọc, không chèn bản ghi vào bảng assets hoặc giao dịch Supabase; không tính KPI, không cung cấp nút mượn hoặc ghép. Ảnh do AI tạo để minh họa, không dùng thay cho ảnh món thật.

Danh mục Shared Access (`/shared`) và Direct Match (`/direct`) cũng hiển thị trực tiếp 6 món minh họa tương ứng dưới kho thật; mục minh họa luôn tách rõ ràng khỏi hàng có thể giao dịch.

## Tem QR và nhắc hạn
- Mỗi phụ kiện thực tế có URL cố định `/asset/RC-xxxxx`. Quét bằng camera điện thoại, xem hồ sơ theo quyền đọc hiện có. Người dùng có thể gửi yêu cầu tương thích nếu món đã qua QC và còn sẵn sàng.
- Quản trị → Kho & QC → In tem QR (hoặc Tem QR riêng từng món). Trang `/labels` có bộ lọc mã / tuyến, tải PNG 640 px và in / lưu PDF A4 (tem 59 × 35 mm trở lên tùy tên). Tem mẫu chỉ thử quét và không là hàng thật. Không để thông tin cá nhân hay mã xác thực trong QR.
- Migration `20261219070207_automatic_reminders.sql` bật Supabase Cron `reconnect-automatic-reminders` mỗi 5 phút. Chạy một lần mỗi pha: nhắc trả trước 24 giờ (khi đã nhận), nhắc quá hạn; nhắc mốc phản hồi 7/30 ngày khi đến hạn và nhắc lại sau 3 ngày nếu chưa phản hồi. Dùng khóa chống gửi trùng; món đã trả và phản hồi đã hoàn thành không tạo nhắc mới.
- Thông báo hiện trong ứng dụng, có đồng hồ và làm mới thông báo khi tab đang hiển thị; chưa gửi email, SMS hoặc push ngoài trình duyệt. Người dùng nhận được thông báo khi đăng nhập / mở website; cron chạy độc lập với trình duyệt. Quản trị có bộ lọc sắp đến hạn và quá hạn. Không thay đổi KPI từ hoạt động nhắc hạn.
- Biến môi trường không chứa khóa riêng hoặc dịch vụ email mới; địa chỉ in trên tem là URL production `https://reconnect-ecru.vercel.app`, cần giữ alias này nếu chuyển tên miền.
