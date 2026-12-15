# Hướng dẫn nhanh · Thí nghiệm 4

**[Xem ví dụ 40 Hz hoàn chỉnh](example/README.md)** · Xem [8 tệp MAT mô phỏng](example/input/), [đồ thị và bảng tính](example/output/40Hz/) ngay trên GitHub. Sau khi cài thư viện, chạy `julia --project=. example/run_example.jl` để xử lý đúng 8 tệp có sẵn. Đối chiếu thư mục results_example với example/output. Thời lượng mô phỏng TN3 và TN4 là 0,40 s và 0,80 s. Không dùng các số liệu này thay cho kết quả đo thật.

Gói này xử lý bản ghi 2U + 2I của động cơ không đồng bộ. Bạn cần Julia từ 1.10. Mở terminal trong thư mục chứa run.jl sau khi giải nén. Chạy riêng từng lệnh.

## Chạy thử trước khi có dữ liệu

~~~sh
julia --project=. -e "using Pkg; Pkg.instantiate()"
julia --project=. run.jl --demo
~~~

Mở demo_results/40Hz/report.md bằng chế độ xem trước Markdown hoặc mở comparison.svg bằng trình duyệt. Dữ liệu 25 và 40 Hz này là mô phỏng. Không đưa chúng vào báo cáo như kết quả đo.

## Dùng dữ liệu của bạn

1. Trong data, tạo LR3/40 và LR4/40 nếu bạn đo ở 40 Hz. Có thể dùng tên 29-10-2026 và 26-11-2026 tương ứng. Thêm các thư mục 20, 25, 30… khi có dữ liệu.
2. Đặt đủ bốn tệp C1_1.mat đến C4_1.mat vào đúng thư mục cho lần đo số 1. Giữ nguyên tiền tố AKIP nếu có. Lần đo 2 dùng đuôi _2.mat. Mỗi tệp cần có C1_time, C1_data và Vertical_unit tương ứng với số kênh. Thời gian tính bằng giây.
3. Kiểm tra MAP trong settings.jl theo đúng thứ tự uAB, uCB, iA, iC. Ví dụ TN4 dùng (1, 2, -4, 3) nghĩa là điện áp C1, C2 và dòng −C4, C3. Phải kiểm tra lại với sơ đồ thực tế của bạn.
4. Nếu có số đo tốc độ và mômen, sao chép measurements.example.csv thành measurements.csv rồi điền từng dòng. Để trống các giá trị chưa biết. Kiểm tra số đôi cực POLE_PAIRS trước khi tính độ trượt.
5. Chọn một lệnh tương ứng dưới đây.

| Mục đích | Lệnh |
|---|---|
| Xử lý tất cả tần số hiện có | `julia --project=. run.jl` |
| Chỉ xử lý 40 Hz | `julia --project=. run.jl 40` |
| Chọn nhiều tần số | `julia --project=. run.jl 20 25 40` |
| Kiểm thử | `julia --project=. test/runtests.jl` |

## Lấy kết quả viết báo cáo

Mỗi lần chạy tạo thư mục riêng như results, results_2. Xem đường dẫn cuối terminal.

- Kiểm tra issues.csv trước. Nếu chỉ có tiêu đề, chương trình chưa phát hiện lỗi xử lý. Những bản ghi lỗi có thể có tệp dở dang, chỉ dùng các bản ghi có tên trong summary.csv.
- Mở 40Hz/report.md, pairs.csv và comparison.svg để chọn cặp so sánh. Dòng gần bằng nhau chưa chứng minh tốc độ và mômen bằng nhau.
- Trong LR4_3, mở C1.svg đến C4.svg để xem từng kênh gốc. Nhóm overview, cycles, pwm lần lượt là toàn bản ghi, khoảng hai chu kỳ và đoạn 2 ms. U, I, P là điện áp, dòng điện và công suất.
- power.csv chứa RMS, P, Sₐ, PF. phases.csv, sequence.csv và polarity.csv dùng kiểm tra pha và cực tính. harmonics.csv và balance.csv dùng cho phần sóng hài và cân bằng công suất.
- duration.svg so sánh đoạn giữa với toàn bản ghi. control.svg đối chứng bằng tín hiệu sin, windows.svg so sánh ba hàm cửa sổ. peaks.csv liệt kê các cực đại. slip.csv phân biệt độ trượt giả định và độ trượt tính từ tốc độ đã nhập.
- Đừng kết luận gãy thanh rôto chỉ vì có hai đỉnh đối xứng. Hãy xem tín hiệu sin đối chứng, độ phân giải và khả năng lặp lại ở cùng tải.

Hình SVG chèn trực tiếp được vào Word hoặc Typst. Xem [REPORT.md](REPORT.md) để biết cách trình bày bằng tiếng Nga. Gói tạo bảng, hình và tóm tắt Markdown. Người thực hiện tự viết nhận xét dựa trên số liệu và điều kiện đo của mình.
