<p align="center">
  <img src="design/icon-256.png" width="128" height="128" alt="Biểu tượng Dấu">
</p>

<h1 align="center">Dấu</h1>

<p align="center">Gõ tiếng Việt chính xác, tức thì trên macOS.</p>

<p align="center">
  <a href="https://github.com/tranlynhathao/Dau/releases/latest"><img src="https://img.shields.io/github/v/release/tranlynhathao/Dau" alt="Bản phát hành"></a>
  <a href="https://github.com/tranlynhathao/Dau/actions/workflows/ci.yml"><img src="https://github.com/tranlynhathao/Dau/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-blue" alt="macOS 13+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT"></a>
</p>

Dấu chạy trên thanh menu và gõ thẳng vào ứng dụng, cùng cách với OpenKey. Phím nào không làm đổi chữ thì đi thẳng tới ứng dụng như khi không có bộ gõ. Khi một phím làm đổi chữ (`tieng` + `s`), Dấu chỉ xoá phần khác nhau rồi gõ lại đúng phần đó.

## Tính năng

- **Telex đầy đủ.** Dấu thanh `s f r x j`, xoá dấu `z`, các phím `aa ee oo aw ow uw w dd`. Dấu thanh gõ ở đâu trong từ cũng được: `tasn` ra *tán*, `vieejt` hay `vietje` đều ra *việt*.
- **Gõ ư theo nhiều cách.** `w` đứng riêng ra *ư*. `thw` + `ong` ra *thương*, `giwx` ra *giữ*.
- **Gõ lặp để huỷ.** Gõ lại phím vừa dùng thì bỏ dấu đó: `ass` ra *as*, `ww` ra *w*.
- **Sửa được từ đã gõ.** Xoá lùi vào một từ đã gõ xong thì gõ dấu tiếp được ngay. Gõ `a`, dấu cách, xoá, rồi `s` thì ra *á*. Một từ bị gõ nhầm cũng nhận dấu lại sau khi xoá phần nhầm.
- **Từ tiếng Anh giữ nguyên.** Từ không thể là tiếng Việt thì giữ như gõ (`commit`, `status`, `class`). Những từ tiếng Anh dễ bị Telex đổi (`test`, `pass`, `data`) được trả lại khi hết từ. Từ kết thúc bằng `c`, `ch`, `p`, `t` mà hết từ vẫn chưa có dấu thanh, và chỉ mang dấu do gõ đúp nguyên âm, cũng được trả lại như gõ: `deep`, `root`, `keep`. Nếu đó là từ tiếng Việt gõ thiếu dấu thì xoá lùi rồi gõ thêm: `vieet`, dấu cách, xoá, `j` ra *việt*. Từ vừa là tiếng Anh vừa là tiếng Việt (`is`/`í`, `of`/`ò`, `has`/`há`) đi theo các từ đứng trước: `this is a test` giữ tiếng Anh, `đi ò` giữ tiếng Việt. `as` và `its` là `á` và `ít`, kể cả ở đầu dòng hay sau một từ mượn (`cái harness á`, `model ít tham số`); chúng chỉ là tiếng Anh giữa câu tiếng Anh (`it is as`, `it has its own`). Gõ đúp phím dấu luôn ra chữ tiếng Anh (`hass` → `has`). Ngược lại, một từ đã ra tiếng Anh mà bạn cần tiếng Việt thì xoá lùi vào từ đó và gõ lại đúng các phím vừa xoá: `bánh test`, xoá `st`, gõ lại `st` ra *bánh tét*. Thêm từ của bạn vào `~/.config/dau/english.txt`, mỗi dòng một từ; những từ này luôn là tiếng Anh.
- **Nhớ chế độ theo từng ứng dụng.** Đổi Việt/Anh bằng <kbd>⌥</kbd> + <kbd>.</kbd>. Thanh menu hiện **V** khi gõ tiếng Việt, **E** khi gõ tiếng Anh.
- **Dấu kiểu cũ hay kiểu mới.** Kiểu cũ (*hòa, thủy*) là mặc định, kiểu mới (*hoà, thuỷ*) chọn trong menu.
- **Tự đứng ngoài khi cần.** Dấu không làm gì khi đang chọn một bộ gõ khác của macOS (ví dụ Pinyin), và không đọc được phím trong ô mật khẩu (macOS chặn mọi bộ gõ ở đó).
- **Lệnh `dau`.** Dùng cho Neovim, tmux hay script (xem bên dưới).

## Cài đặt

### Cách nhanh

```sh
curl -fsSL https://raw.githubusercontent.com/tranlynhathao/Dau/main/scripts/get.sh | bash
```

Script tải bản phát hành mới nhất và cài vào `/Applications` (hoặc `~/Applications`). Nó cũng đặt lệnh `dau` vào `~/.local/bin`, rồi mở Dấu.

### Tải tay

Tải `Dau.dmg` ở trang [Releases](https://github.com/tranlynhathao/Dau/releases/latest) rồi kéo Dấu vào Applications. Dấu chưa được Apple công chứng (notarize), nên lần mở đầu macOS sẽ chặn. Bạn vào System Settings → Privacy & Security, kéo xuống và chọn **Open Anyway**.

### Cấp quyền

Dấu cần quyền **Accessibility** để đọc phím bạn gõ và gõ chữ có dấu vào ứng dụng. Bạn bật quyền ở System Settings → Privacy & Security → Accessibility. Trong lúc chưa có quyền, thanh menu hiện **!**.

Sau mỗi lần cập nhật, bạn tắt rồi bật lại Dấu trong danh sách đó. Đây là cách macOS xử lý với ứng dụng chưa có chữ ký nhà phát triển.

Nếu đang dùng một bộ gõ khác cũng gõ thẳng như OpenKey, EVKey hay GoTiengViet, bạn hãy thoát nó trước. Hai bộ gõ cùng chạy sẽ xử lý một phím hai lần.

## Dùng

| Việc | Cách |
|---|---|
| Đổi Việt / Anh cho ứng dụng đang dùng | <kbd>⌥</kbd> + <kbd>.</kbd>, hoặc menu V/E |
| Dấu kiểu cũ / mới, từ tiếng Anh, mở cùng máy | menu V/E |
| Thử bộ chuyển Telex | `dau type tieengs Vieejt` |

### Lệnh `dau`

```text
dau vi | en | toggle   đổi chế độ cho ứng dụng đang dùng
dau hold | release     tạm gõ tiếng Anh rồi trả lại (Neovim normal mode)
dau reload             đọc lại ~/.config/dau/english.txt
dau status             vi / en
dau bench [số vòng]    đo thời gian lõi Telex xử lý mỗi phím
dau type <phím>        in ra chữ mà các phím Telex tạo thành
dau sim <phím>         mô phỏng gõ vào một ô chữ; < là xoá lùi
```

### Neovim

Để Neovim tự chuyển sang tiếng Anh ở normal mode và trả lại khi vào insert mode:

```lua
local function dau(cmd) vim.fn.jobstart({ "dau", cmd }, { detach = true }) end
vim.api.nvim_create_autocmd({ "InsertLeave", "FocusLost", "VimLeave" }, { callback = function() dau("hold") end })
vim.api.nvim_create_autocmd("InsertEnter", { callback = function() dau("release") end })
```

## Quyền riêng tư

Dấu không kết nối mạng, không gửi dữ liệu đi đâu. Nhật ký phím (để báo lỗi) chỉ bật được từ menu của Dấu. Khi đang ghi, thanh menu hiện dấu chấm (V•). Nhật ký nằm ở `~/Library/Logs/Dau/keys.log`, chỉ tài khoản của bạn đọc được, và tự tắt rồi xoá sau 5 phút, khi bạn tắt, hoặc khi Dấu thoát. Nhật ký chỉ ghi phím lúc Dấu đang gõ tiếng Việt, không ghi gì trong trình quản lý mật khẩu (1Password, Bitwarden, Passwords…), và không thể thấy phím trong ô mật khẩu vì macOS không chuyển phím ở đó cho Dấu. Lệnh `dau` chỉ đổi được chế độ gõ, không bật được nhật ký.

## Build từ mã nguồn

Cần Xcode 16 (Swift 5.10 trở lên) và macOS 13 trở lên.

```sh
swift test               # bộ test của lõi Telex
swift run -c release DauApp --bench   # đo cả đường xử lý một phím trong ứng dụng, không theo dõi bàn phím
scripts/install.sh       # build và cài vào ~/Applications, lệnh dau vào ~/.local/bin (*)
scripts/package.sh 0.1.0 # tạo dist/Dau.zip, dist/Dau.dmg (universal)
```

(*) Bản build bằng `install.sh` được ký sao cho macOS giữ quyền Accessibility sau mỗi lần build lại. Đổi lại, bất kỳ app nào ký cùng bundle id cũng khớp với quyền đó. Vì vậy chỉ dùng cách này trên máy của chính bạn; bản phát hành dùng chữ ký gắn với đúng bản build.

Cấu trúc:

- `Sources/DauEngine`: lõi Telex, không phụ thuộc AppKit. Gồm luật chính tả, cách đặt dấu, xử lý xoá lùi và tính phần chữ cần gõ lại.
- `Sources/DauApp`: ứng dụng thanh menu. Đọc phím, gửi phần chữ đã sửa, nhớ chế độ theo ứng dụng.
- `Sources/dau`: lệnh dòng lệnh.
- `design/`: mã nguồn biểu tượng (`make_icon.py` vẽ chữ *ấ* bằng hình học, không dùng phông chữ).

Bộ test sinh mọi âm tiết tiếng Việt hợp lệ và gõ mỗi âm tiết theo các thứ tự phím người ta hay dùng. Có các thứ tự: dấu thanh ở cuối hoặc ngay sau nguyên âm; dấu mũ, dấu móc gõ ngay hoặc để cuối từ; `w` hoặc `uw`; `uow` hoặc `wo`. Mỗi cách gõ phải ra đúng chữ. Bộ test còn gõ thử hàng nghìn chuỗi phím ngẫu nhiên có xen xoá lùi, để chắc rằng chữ trong ứng dụng luôn khớp với chữ Dấu đang tính.

## Đóng góp

Báo lỗi gõ sai ở [Issues](https://github.com/tranlynhathao/Dau/issues), ghi rõ các phím bạn đã gõ và chữ ra trên màn hình. Xem [CONTRIBUTING.md](CONTRIBUTING.md).

## Giấy phép

[MIT](LICENSE). Mã nguồn của Dấu là mã mới. Cách gửi phím của OpenKey (GPL-3.0) chỉ được dùng làm tham khảo hành vi.
