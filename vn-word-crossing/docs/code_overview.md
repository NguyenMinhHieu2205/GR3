# Tổng quan code game đoán chữ

Game được chia thành 4 nhóm chính: màn hình, dữ liệu, sinh bàn chơi và trạng thái ván chơi.

## Luồng chạy chính

1. `Main.tscn` chạy script `scripts/main.gd`.
2. `main.gd` hiển thị menu, đọc độ khó người chơi chọn, rồi load dữ liệu từ `tutu.csv`.
3. `DataLoader` đọc CSV và tạo danh sách `WordEntry`.
4. `LevelGenerator` chọn số từ phù hợp với độ khó.
5. `BoardGenerator` đặt các từ đó lên bảng ô chữ. Nếu từ là cụm từ có khoảng trắng, bảng sẽ dùng bản đã bỏ khoảng trắng.
6. `GameState` lưu bảng, từ đã đặt, tiến độ đoán, thời gian và lịch sử.
7. `UIController` nhận `GameState`, vẽ bảng, danh sách gợi ý, ô nhập đáp án và các nút trợ giúp.
8. `InputController` xử lý thao tác chọn ô, nhập chữ và chọn dấu tiếng Việt.

## Vai trò từng script

- `main.gd`: điều phối toàn bộ game. Đây là file nên đọc đầu tiên.
- `data_loader.gd`: đọc `tutu.csv`, bỏ dòng lỗi/trùng và cache dữ liệu.
- `word_entry.gd`: model đơn giản cho một từ. `word` giữ đáp án gốc, còn `puzzle_word` là bản bỏ khoảng trắng để đặt lên bảng.
- `level_generator.gd`: chọn một tập từ cho màn chơi. Logic hiện ưu tiên các từ có chữ cái giao nhau.
- `board_generator.gd`: tạo lưới ô chữ và tìm vị trí đặt từng từ.
- `game_state.gd`: lưu toàn bộ trạng thái đang chơi và hỗ trợ kiểm tra đáp án/gợi ý/lưu game.
- `ui_controller.gd`: dựng giao diện chơi, cập nhật ô chữ, gợi ý, trạng thái, thống kê và popup thắng.
- `input_controller.gd`: xử lý cách người chơi chọn ô/từ và nhập chữ tiếng Việt.
- `tile.gd`: script cho một ô trên bảng.
- `diacritic_helper.gd`: tách chữ tiếng Việt thành chữ cái cơ bản, biến thể và dấu thanh.
- `vietnamese_normalizer.gd`: chuẩn hóa chuỗi để so đáp án tiếng Việt.
- `save_manager.gd`: lưu và tải ván chơi từ `user://save_game.json`.

## Cách nhập đáp án

Người chơi không điền từng chữ trực tiếp vào ô chữ. Người chơi chọn một gợi ý hoặc một ô trên bảng, nhập đáp án vào ô `Từ đoán`, rồi bấm `Đoán`.

Ví dụ: nếu đáp án trong dữ liệu là `a dua`, bảng sẽ đặt các chữ như `adua`. Khi đoán, người chơi nhập `a dua` hoặc `adua` đều được tính đúng.

## Gợi ý và điểm số

Danh sách gợi ý không hiện sẵn toàn bộ nghĩa. Khu vực gợi ý chỉ có các nút số tự xuống dòng. Khi người chơi bấm vào một số hoặc một ô trên bảng, dòng tiêu đề mới hiện nghĩa của từ đang được chọn.

Điểm được tính khi đoán đúng:

- Mỗi chữ trong từ được 100 điểm.
- Có thêm tối đa 300 điểm thưởng tốc độ.
- Mỗi giây đã dùng cho từ đó trừ 10 điểm thưởng tốc độ.
- Điểm cuối cùng nhân với tỉ lệ chữ chưa được gợi ý.
- Ví dụ từ 4 chữ đã lộ 3 chữ thì chỉ nhận 1/4 điểm.
- Nếu dùng `Lộ cả từ`, từ đó không nhận điểm.
- Đồng hồ của một từ chỉ chạy khi từ đó đang được chọn. Nếu chuyển sang từ khác, đồng hồ của từ cũ tạm dừng.

Kỷ lục điểm cao nhất và tổng sao được lưu riêng trong `user://records.json`, nên không mất khi chỉ chơi ván mới.

## Nhiệm vụ và sao

Mỗi ván có 3 nhiệm vụ, mỗi nhiệm vụ hoàn thành được 1 sao:

- Luôn có nhiệm vụ hoàn thành màn.
- Luôn có nhiệm vụ đạt một mốc điểm. Mốc này bằng khoảng 65% điểm tối đa lý thuyết của các từ trong màn.
- Nhiệm vụ thứ ba được chọn ngẫu nhiên, ví dụ dùng tối đa vài gợi ý, đoán đúng liên tiếp, hoàn thành trong thời gian giới hạn, không dùng `Lộ cả từ`, hoặc giữ tỉ lệ đoán đúng ít nhất 80%.

Sao vừa là thành tích vừa là tài nguyên:

- Người chơi mới có sẵn 3 sao để thử gợi ý.
- `Lộ 1 chữ` tốn 1 sao.
- `Lộ cả từ` tốn 3 sao.
- Khi thắng màn, game cộng số sao nhiệm vụ hoàn thành vào tổng sao.
- Mỗi ván chỉ cộng sao một lần nhờ biến `stars_awarded` trong `GameState`.

## Độ khó hiện tại

- Dễ: chọn ngẫu nhiên 5-6 từ, bảng 10x10.
- Vừa: chọn ngẫu nhiên 8-10 từ, bảng 13x13.
- Khó: chọn ngẫu nhiên 12-15 từ, bảng 16x16.

Nếu một lần sinh bảng không đặt đủ số từ tối thiểu, `main.gd` sẽ thử lại nhiều lần và giữ bảng tốt nhất.
`BoardGenerator` chỉ chấp nhận từ được đặt nếu nó giao ít nhất một chữ với từ khác. Sau khi sinh xong, từ nào còn cô lập sẽ bị loại khỏi bảng.

## Ý tưởng phát triển tiếp

- Thêm điểm số: trừ điểm khi dùng gợi ý, cộng điểm khi đoán đúng liên tiếp.
- Thêm combo: đoán đúng nhiều từ liên tiếp trong thời gian ngắn thì được nhân điểm.
- Thêm giới hạn thời gian theo độ khó: dễ thoải mái, vừa có đồng hồ, khó có thử thách thời gian.
- Thêm chủ đề từ vựng: gia đình, trường học, ẩm thực, địa danh, lịch sử.
- Thêm chế độ học tiếng Việt: sau khi đoán đúng, hiện ví dụ đặt câu cho từ đó.
- Thêm nhiệm vụ ngày: mỗi ngày sinh một màn cố định để người chơi quay lại.
- Thêm thành tích: hoàn thành không dùng gợi ý, hoàn thành dưới 3 phút, đoán đúng 10 từ liên tiếp.
