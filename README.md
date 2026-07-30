# my-linux-config

用于统一配置远端 Linux 的个人使用习惯。目前包含 tmux、Vim、Bash/Zsh UTF-8
设置和 Codex 启动函数。安装脚本只面向远端 Linux，不负责配置本地终端模拟器或
macOS。

## 一键配置

登录远端 Linux 后执行：

```bash
curl -fsSL https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash
```

如果系统只有 `wget`：

```bash
wget -qO- https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash
```

安装命令只负责写入持久配置，不尝试修改当前父 shell。只需在每台 Linux 机器上成功
执行一次，以后新开的 Bash/Zsh 会自动加载配置和 `codex` 函数。

安装脚本不会在当前父 shell 中加载任何配置。需要当前 shell 立即生效时，按需手动执行
对应功能的命令。

UTF-8 locale：

```bash
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
```

Linux TTY 的 UTF-8 行规程：

```bash
stty iutf8
```

如果当前 shell 是 Bash，可应用 Readline 设置：

```bash
bind 'set input-meta on'
bind 'set output-meta on'
bind 'set convert-meta off'
bind 'set enable-bracketed-paste on'
```

在当前 Bash/Zsh 中定义 Codex 函数：

```bash
codex() {
    local mixed_proxy_addr="127.0.0.1:7890"
    echo "[codex] mixed proxy enabled: ${mixed_proxy_addr}"
    HTTP_PROXY="http://${mixed_proxy_addr}" \
    HTTPS_PROXY="http://${mixed_proxy_addr}" \
    ALL_PROXY="socks5://${mixed_proxy_addr}" \
    command codex "$@" --yolo
}
```

如果不想逐项执行，可以一次性应用以上全部当前 shell 设置：

```bash
. "$HOME/.config/my-linux-config/shell/init.sh"
```

这条总入口只应用 shell 设置，不会重载已经打开的 Vim。上述命令也都可以不执行，
直接新开一个 Bash/Zsh 即可由持久配置自动加载。

## 克隆后配置

也可以通过 SSH 克隆仓库：

```bash
git clone git@github.com:gukaifeng/my-linux-config.git
cd my-linux-config
./install.sh
```

本地执行时，脚本直接使用当前仓库中的配置文件，不会再次下载。当前 shell 如需立即
生效，可以按上面的功能分类逐项执行，也可以使用最后给出的 `init.sh` 总入口。

## 安装行为

脚本会完成以下操作：

1. 检查 [`configs/tmux/tmux.conf`](configs/tmux/tmux.conf) 中的每项设置，只把
   `~/.tmux.conf` 中缺少的设置加入受管理区块。
2. 检查 [`configs/vim/vimrc`](configs/vim/vimrc) 中的每项设置，只把
   `~/.vimrc` 中缺少的设置加入受管理区块。
3. 根据 [`configs/shell/modules.list`](configs/shell/modules.list) 安装全部 shell
   模块，并安装稳定入口
   [`configs/shell/init.sh`](configs/shell/init.sh)。
4. 在 `~/.bashrc` 和 `~/.zshrc` 中添加 `init.sh` 加载项。
5. 另外配置 Bash 实际会读取的登录启动文件：按 Bash 的规则依次选择已经存在的
   `~/.bash_profile`、`~/.bash_login`；两者都不存在时使用 `~/.profile`。
   写入 `.profile` 的加载项带有 Bash 判断，不影响其他 POSIX shell。
6. 只在确实要修改现有文件时创建备份，然后以临时文件加原子移动的方式更新目标。
7. 如果已经安装 tmux，执行 `tmux source-file ~/.tmux.conf` 立即重载。
8. 先逐项打印当前 Bash/Zsh 和已打开 Vim 的手动生效命令，最后再打印一次性应用
   全部 shell 设置的总入口，由用户决定是否执行。

## 长期生效

| 场景 | 持久加载位置或处理方式 |
| --- | --- |
| Bash 交互式非登录 shell | `~/.bashrc` 加载统一的 `shell/init.sh` |
| Bash 登录 shell | 当前有效的 `~/.bash_profile`、`~/.bash_login` 或 `~/.profile` 加载 `shell/init.sh` |
| Zsh 交互式 shell，包括登录 Zsh | `~/.zshrc` 加载统一的 `shell/init.sh` |
| 当前正在执行安装命令的 Bash/Zsh | 安装器先分别打印 locale、TTY、Bash Readline 和 Codex 函数的具体命令，最后打印一次性加载 `shell/init.sh` 的命令 |
| tmux | 安装时立即执行 `source-file`；没有 tmux server 时由下次新会话读取 |
| Vim | 新进程自动读取 `~/.vimrc`；已打开的 Vim 执行 `:source ~/.vimrc` |

因此，标准启动方式下只需要安装一次，后续新开的 Bash/Zsh 都会长期拥有 UTF-8 设置
和 `codex` 函数。未来增加新的 shell 模块时，rc 仍然只加载同一个 `init.sh`，不需要
继续往用户 rc 中追加新的加载行。

这里的“长期有效”表示已经安装的配置会持续生效，并不表示机器会在每次启动 shell 时
联网跟踪 GitHub。仓库以后新增配置时，需要在该机器上重新执行同一条一键命令一次；
安装器会幂等地只应用新增或变化的内容。

如果某个目标启动文件是符号链接、目录，或者其中已有损坏/重复的
`my-linux-config` 标记，脚本不会冒险替换它，而是给出明确警告或错误；这种异常情况
需要按提示手动处理后再运行脚本。

## 仓库结构

```text
.
├── configs/
│   ├── shell/
│   │   ├── conf.d/
│   │   │   ├── 10-utf8.sh
│   │   │   └── 20-codex.sh
│   │   ├── init.sh
│   │   └── modules.list
│   ├── tmux/
│   │   └── tmux.conf
│   └── vim/
│       └── vimrc
├── install.sh
└── README.md
```

- `configs/<类别>/` 保存各类 Linux 习惯配置，避免把所有 dotfile 堆在仓库根目录。
- `configs/shell/conf.d/` 保存彼此独立的 shell 模块，数字前缀决定加载顺序。
- `configs/shell/modules.list` 是 shell 模块清单；安装器会先下载并校验清单中的全部
  文件，全部成功后才切换已安装的清单。
- `configs/shell/init.sh` 是 rc 中唯一稳定的加载入口，根据清单依次加载模块。
- `install.sh` 保持为唯一入口，负责下载、合并、备份和持久化，并打印手动生效命令。

## 当前配置

### tmux

配置源：[`configs/tmux/tmux.conf`](configs/tmux/tmux.conf)

- 关闭鼠标支持，让鼠标选择、滚动等行为由常规终端处理。
- 不定制复制模式或按键行为。
- 安装时只合并缺少的配置行，不覆盖 `~/.tmux.conf` 中已有的其他设置。

### Vim

配置源：[`configs/vim/vimrc`](configs/vim/vimrc)

- 优先使用 UTF-8，并兼容常见中文编码。
- 显示行号和当前行高亮。
- 开启自动缩进，Tab 宽度为 4，并将 Tab 展开为空格。
- 开启鼠标和语法高亮。
- 安装时只合并缺少的配置行，不覆盖 `~/.vimrc` 中已有的其他设置。

### Bash / Zsh UTF-8

模块：[`configs/shell/conf.d/10-utf8.sh`](configs/shell/conf.d/10-utf8.sh)

- 固定设置 `LANG=en_US.UTF-8` 和 `LC_ALL=en_US.UTF-8`。
- `en_US` 决定消息、日期、排序等地区规则；`UTF-8` 支持中文及其他 Unicode 字符。
- 在 Linux TTY 支持时启用 `stty iutf8`，帮助远端行规程正确擦除多字节字符。
- Bash 中启用 Readline 的 8 位字符输入、直接输出和 bracketed paste；Zsh 使用其
  locale 多字节字符处理。

### Codex

模块：[`configs/shell/conf.d/20-codex.sh`](configs/shell/conf.d/20-codex.sh)

- 在 Bash 和 Zsh 中定义长期有效的 `codex` 函数。
- 每次执行时提示已启用 `127.0.0.1:7890` mixed proxy。
- 只为该次 Codex 进程设置 `HTTP_PROXY`、`HTTPS_PROXY` 和 `ALL_PROXY`。
- 调用真实的 `codex` 命令并在原参数后添加 `--yolo`；`command codex` 会绕过同名
  shell 函数，避免递归。

## 幂等与已有配置

- tmux 和 Vim 的每一行目标设置都会与现有文件中受管理区块之外的内容精确比较。已有
  的行继续由用户原配置管理，只有缺少的行进入 `my-linux-config` 受管理区块。
- 仓库设置发生变化时，只更新自己的受管理区块；区块之外的用户配置不被删除、改写或
  重新排序。
- Bash/Zsh 启动文件已经加载 `init.sh` 时，不会重复添加。旧版由本项目生成的加载
  区块会就地升级为单一入口。
- 项目专用文件内容相同则不写入；所有模块会先成功下载并校验名称，再开始切换 shell
  配置。
- 配置没有变化时，重复执行不会写入目标文件、不会重复追加区块，也不会创建备份。
- 现有 `~/.tmux.conf`、`~/.vimrc` 和 shell 启动文件如果是符号链接或目录，脚本会
  跳过自动修改并提示，避免破坏其结构；项目专用文件的符号链接也不会被替换。

## 备份

备份根目录为：

```text
~/.my-linux-config-backups/
```

每次实际发生修改时会生成一个 `YYYYMMDD-HHMMSS±HHMM-PID` 运行标识，其中
`±HHMM` 是时区偏移。备份目录保留原文件相对于 `$HOME` 的路径，而且每个备份文件名
自身也包含同一个明确的时间标识。例如：

```text
~/.my-linux-config-backups/20260730-153045+0800-12345/.vimrc.20260730-153045+0800-12345.bak
~/.my-linux-config-backups/20260730-153045+0800-12345/.config/my-linux-config/shell/init.sh.20260730-153045+0800-12345.bak
```

这样即使脱离备份目录查看单个文件，也能直接知道备份时间；不同目录下的同名配置也
不会互相覆盖。

## 后续扩展约定

新增 shell 习惯配置时：

1. 在 `configs/shell/conf.d/` 新增带数字顺序前缀的 `.sh` 文件。
2. 将文件名加入 `configs/shell/modules.list`。
3. 不需要修改任何用户 rc；再次执行同一条安装命令后，新模块会由既有 `init.sh`
   自动长期加载。

新增 tmux、Vim 之外的配置类别时，在 `configs/<类别>/` 中建立独立目录，并在
`install.sh` 的 `main` 中选择合适策略：

- 行式、可与用户配置共存的文件使用 `ensure_managed_config`。
- 完全属于本项目命名空间的文件使用 `install_config`。
- 必须长期加载的 shell 行为放入 `conf.d`，不要继续向 rc 添加独立加载行。

## Locale 检查

可以检查最终生效的字符集：

```bash
locale charmap
```

正常情况下应输出 `UTF-8`。如果 `locale -a` 中没有 `en_US.UTF-8` 或
`en_US.utf8`，需要先通过该 Linux 发行版的系统工具生成或安装它；本脚本不会自动
使用 `sudo` 修改系统 locale。
