# my-linux-config

我的远端 Linux 习惯配置。目前包含 tmux、Vim、Bash/Zsh UTF-8 配置和 Codex 启动函数。
安装脚本只面向远端 Linux，不负责配置本地终端模拟器或其他操作系统。

## 一键配置

登录远端 Linux 后执行：

```bash
(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash) && . "$HOME/.config/my-linux-config/shell/utf8.sh" && . "$HOME/.config/my-linux-config/shell/codex.sh"
```

如果系统只有 `wget`：

```bash
(set -o pipefail; wget -qO- https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash) && . "$HOME/.config/my-linux-config/shell/utf8.sh" && . "$HOME/.config/my-linux-config/shell/codex.sh"
```

命令末尾的两个 `.` 会在当前 Bash/Zsh 中加载 UTF-8 配置和 Codex 函数。安装脚本是
子进程，无法直接修改调用它的父 shell 环境，因此这一段不能省略；圆括号中的
`pipefail` 用于确保下载失败时不会继续加载旧配置。

脚本会完成以下操作：

1. 检查仓库 [`.tmux.conf`](.tmux.conf) 中的每项设置，只把
   `~/.tmux.conf` 中缺少的设置加入受管理区块。
2. 检查仓库 [`.vimrc`](.vimrc) 中的每项设置，只把 `~/.vimrc` 中缺少的设置加入
   受管理区块。
3. 将 [`shell/utf8.sh`](shell/utf8.sh) 和 [`shell/codex.sh`](shell/codex.sh)
   安装到 `~/.config/my-linux-config/shell/`，并在现有 `~/.bashrc` 和
   `~/.zshrc` 中添加缺少的加载项，使两个 shell 都自动加载它们，不覆盖其中已有
   设置；已有相同的 `.` 或 `source` 加载命令时不会重复添加。
4. 只在确实需要修改现有文件时，先备份到
   `~/.my-linux-config-backups/<日期时间>/`。
5. 如果已安装 tmux，执行 `tmux source-file ~/.tmux.conf` 立即重载配置。
   当前没有运行中的 tmux server 时，配置会在下次启动 tmux 时生效。
6. 尽可能立即应用 Linux TTY 和当前安装进程的 UTF-8 设置，并打印无法跨进程自动完成
   的当前 shell/Vim 生效命令。

重复执行是安全的：脚本每次都会先检查已有设置。配置没有变化时不会写文件、不会重复
追加受管理区块，也不会产生多余备份。tmux、Vim、Bash 和 Zsh 文件中不属于
`my-linux-config` 受管理区块的内容会原样保留。

> 上述下载命令在仓库公开且 `main` 分支已推送后可用。执行远程脚本前，也可以先打开
> [`install.sh`](install.sh) 检查其内容。

## 克隆后配置

也可以通过 SSH 克隆仓库并执行本地脚本：

```bash
git clone git@github.com:gukaifeng/my-linux-config.git
cd my-linux-config
./install.sh && . "$HOME/.config/my-linux-config/shell/utf8.sh" && . "$HOME/.config/my-linux-config/shell/codex.sh"
```

本地执行时，脚本直接使用当前仓库中的配置文件，不需要再次下载。

## 当前配置

### tmux

配置文件：[`~/.tmux.conf`](.tmux.conf)

- 关闭鼠标支持，让鼠标选择、滚动等行为由常规终端处理。
- 不定制复制模式或按键行为。
- 安装时只合并缺少的配置行，不覆盖 `~/.tmux.conf` 中已有的其他设置。

### Vim

配置文件：[`~/.vimrc`](.vimrc)

- 优先使用 UTF-8，并兼容常见中文编码。
- 显示行号和当前行高亮。
- 开启自动缩进，Tab 宽度为 4，并将 Tab 展开为空格。
- 开启鼠标和语法高亮。
- 安装时只合并缺少的配置行，不覆盖 `~/.vimrc` 中已有的其他设置。

### Bash / Zsh UTF-8

共用配置文件：[`shell/utf8.sh`](shell/utf8.sh)

- 固定设置 `LANG=en_US.UTF-8` 和 `LC_ALL=en_US.UTF-8`，让所有 locale 分类统一使用
  美式英语规则和 UTF-8 编码。
- `en_US` 决定消息、日期、排序等地区规则；`UTF-8` 支持中文及其他 Unicode 字符。
- 在 Linux TTY 支持时启用 `stty iutf8`，帮助远端行规程正确擦除多字节字符。
- Bash 中启用 Readline 的 8 位字符输入和直接输出，并在当前 Readline 版本支持时启用
  bracketed paste；Zsh 使用其默认的 locale 多字节字符处理。
- README 中的完整一键命令会在安装完成后立即加载配置；如果只单独执行了
  `./install.sh`，可以手动执行 `. "$HOME/.config/my-linux-config/shell/utf8.sh"`。

### Codex

共用配置文件：[`shell/codex.sh`](shell/codex.sh)

- 在 Bash 和 Zsh 中定义 `codex` 函数。
- 每次执行时提示已启用 `127.0.0.1:7890` mixed proxy，并仅为该次 Codex 进程设置
  `HTTP_PROXY`、`HTTPS_PROXY` 和 `ALL_PROXY`。
- 调用实际的 `codex` 命令并在原参数后添加 `--yolo`；`command codex` 会绕过同名
  shell 函数，避免递归调用。
- 安装脚本会通过 `~/.bashrc` 和 `~/.zshrc` 自动加载此函数。只单独执行
  `./install.sh` 时，可在当前终端执行
  `. "$HOME/.config/my-linux-config/shell/codex.sh"` 立即使用。

## 立即生效

| 配置 | 安装后的处理 |
| --- | --- |
| tmux | 自动执行 `tmux source-file ~/.tmux.conf`；没有运行中的 tmux server 时，下次启动自动读取 |
| Linux TTY | 安装过程中直接应用 `stty iutf8`，管道安装时尝试通过 `/dev/tty` 应用 |
| Bash/Zsh UTF-8 和 Codex 函数 | 完整一键命令末尾在当前 shell 中加载；单独运行脚本时会打印手动加载命令 |
| Vim | 新启动的 Vim 自动读取；已打开的 Vim 需要在 Vim 内执行 `:source ~/.vimrc` |

## 幂等与已有配置

- tmux 和 Vim 的每一行目标设置都会先与现有文件中受管理区块之外的内容进行精确比较。
  已经存在的行由用户原配置继续管理，只有缺少的行才会进入
  `my-linux-config` 受管理区块。
- 仓库中的设置发生变化时，脚本只更新自己的受管理区块；区块之外的用户配置不被删除、
  改写或重新排序。
- `~/.bashrc` 和 `~/.zshrc` 已经加载相应脚本时，不会再添加重复加载项。旧版本生成的
  受管理区块会就地升级。
- `~/.config/my-linux-config/` 下的文件是本项目专用副本：内容相同则不写入，内容变化
  时先备份再原子替换。
- 现有 `~/.tmux.conf`、`~/.vimrc`、`~/.bashrc` 或 `~/.zshrc` 如果是符号链接或
  目录，安装脚本会跳过自动修改并给出提示，避免破坏其结构；项目专用文件的符号链接
  也不会被替换。

可以使用以下命令检查最终生效的字符集：

```bash
locale charmap
```

正常情况下应输出 `UTF-8`。如果 `locale -a` 中没有 `en_US.UTF-8` 或 `en_US.utf8`，
需要先通过该 Linux 发行版的系统工具生成或安装它；本脚本不会自动使用 `sudo` 修改
系统 locale。
