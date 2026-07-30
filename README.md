# my-linux-config

我的 Linux 习惯配置。目前包含 tmux 和 Vim 配置。

## 一键配置

在 Linux 终端中执行：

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
3. 如果目标文件已有不同内容，先备份到
   `~/.my-linux-config-backups/<日期时间>/`。
4. 如果已安装 tmux，执行 `tmux source-file ~/.tmux.conf` 立即重载配置。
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

- 开启鼠标支持。
- 其余复制模式、鼠标选择和按键行为均使用 tmux 默认设置，尽量保持接近常规终端的操作习惯。

### Vim

配置文件：[`~/.vimrc`](.vimrc)

- 优先使用 UTF-8，并兼容常见中文编码。
- 显示行号和当前行高亮。
- 开启自动缩进，Tab 宽度为 4，并将 Tab 展开为空格。
- 开启鼠标和语法高亮。
