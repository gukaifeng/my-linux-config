# my-linux-config

我的远端 Linux 习惯配置。目前包含 tmux、Vim 和 Bash/Zsh UTF-8 配置。
安装脚本只面向远端 Linux，不负责配置本地终端模拟器或其他操作系统。

## 一键配置

登录远端 Linux 后执行：

```bash
curl -fsSL https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash
```

如果系统只有 `wget`：

```bash
wget -qO- https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash
```

脚本会完成以下操作：

1. 将仓库中的 [`.tmux.conf`](.tmux.conf) 安装到 `~/.tmux.conf`。
2. 将仓库中的 [`.vimrc`](.vimrc) 安装到 `~/.vimrc`。
3. 将 [`shell/utf8.sh`](shell/utf8.sh) 安装到
   `~/.config/my-linux-config/shell/utf8.sh`，并在现有 `~/.bashrc` 和
   `~/.zshrc` 末尾添加受管理的加载区块，不覆盖其中已有设置。
4. 如果目标文件已有不同内容，先备份到
   `~/.my-linux-config-backups/<日期时间>/`。
5. 如果已安装 tmux，执行 `tmux source-file ~/.tmux.conf` 立即重载配置。
   当前没有运行中的 tmux server 时，配置会在下次启动 tmux 时生效。

重复执行是安全的：内容没有变化的配置文件不会被覆盖，也不会产生多余备份。

> 上述下载命令在仓库公开且 `main` 分支已推送后可用。执行远程脚本前，也可以先打开
> [`install.sh`](install.sh) 检查其内容。

## 克隆后配置

也可以通过 SSH 克隆仓库并执行本地脚本：

```bash
git clone git@github.com:gukaifeng/my-linux-config.git
cd my-linux-config
./install.sh
```

本地执行时，脚本直接使用当前仓库中的配置文件，不需要再次下载。

## 当前配置

### tmux

配置文件：[`~/.tmux.conf`](.tmux.conf)

- 关闭鼠标支持，让鼠标选择、滚动等行为由常规终端处理。
- 不定制复制模式或按键行为。

### Vim

配置文件：[`~/.vimrc`](.vimrc)

- 优先使用 UTF-8，并兼容常见中文编码。
- 显示行号和当前行高亮。
- 开启自动缩进，Tab 宽度为 4，并将 Tab 展开为空格。
- 开启鼠标和语法高亮。

### Bash / Zsh UTF-8

共用配置文件：[`shell/utf8.sh`](shell/utf8.sh)

- 当前 locale 已经是 UTF-8 时保留原值；否则从系统实际支持的 locale 中依次选择
  `C.UTF-8`、`en_US.UTF-8` 或 `zh_CN.UTF-8` 等常见名称。
- 设置 `LANG` 和 `LC_CTYPE`，让命令输出、字符宽度判断及多字节字符编辑使用 UTF-8。
- 不长期强制设置 `LC_ALL`；仅当继承到的 `LC_ALL` 不是 UTF-8、会覆盖上述设置时将其清除。
- 在 Linux TTY 支持时启用 `stty iutf8`，帮助远端行规程正确擦除多字节字符。
- Bash 中启用 Readline 的 8 位字符输入和直接输出，并在当前 Readline 版本支持时启用
  bracketed paste；Zsh 使用其默认的 locale 多字节字符处理。
- 新配置在重新登录远端 shell 后生效。也可以根据当前 shell 手动执行
  `source ~/.bashrc` 或 `source ~/.zshrc`。

可以使用以下命令检查最终生效的字符集：

```bash
locale charmap
```

正常情况下应输出 `UTF-8`。如果远端 Linux 没有安装任何 UTF-8 locale，需要先通过该
Linux 发行版的系统工具生成或安装一个；本脚本不会自动使用 `sudo` 修改系统 locale。
