# my-linux-config

我的远端 Linux 通用习惯配置，目前包含 tmux、Vim、Bash/Zsh UTF-8 设置和 Codex
启动函数。

## 一键安装

```bash
curl -fsSL https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash
```

只有 `wget` 时：

```bash
wget -qO- https://raw.githubusercontent.com/gukaifeng/my-linux-config/main/install.sh | bash
```

每台 Linux 机器执行一次即可。安装开始时可选择 Bash、Zsh 或自动检测，自动检测
选项会直接显示检测结果，默认选择 Bash。脚本只写入所选 shell 的持久加载配置，
之后新开的 shell 会自动生效。没有交互式终端时同样默认 Bash，也可用
`MY_LINUX_CONFIG_SHELL=bash|zsh|auto` 指定。已经克隆仓库时可直接运行
`./install.sh`。

## 当前终端生效

安装脚本不会自动修改当前父 shell。安装完成后执行：

```bash
. "$HOME/.config/my-linux-config/shell/init.sh"
```

tmux 配置会由安装器尝试执行 `tmux source-file ~/.tmux.conf`；没有运行中的 tmux
server 时，下次启动自动读取。

## 当前配置

- [**tmux**](configs/tmux/tmux.conf)：关闭鼠标支持，不定制复制模式和按键。
- [**Vim**](configs/vim/vimrc)：UTF-8/常见中文编码、行号、当前行、自动缩进、
  4 空格 Tab、鼠标和语法高亮。
- [**Bash/Zsh**](configs/shell/conf.d/10-utf8.sh)：设置 `LANG=en_US.UTF-8`、
  `LC_ALL=en_US.UTF-8` 和 `stty iutf8`；
  Bash 额外配置 Readline 的多字节输入、输出及 bracketed paste。
- [**Codex**](configs/shell/conf.d/20-codex.sh)：使用 `127.0.0.1:7890` mixed
  proxy，并自动添加 `--yolo`。

## 安全与幂等

- tmux、Vim 只合并缺少的配置，不覆盖受管理区块之外的已有内容。
- 只在所选 Bash 或 Zsh 启动文件中添加 `init.sh` 加载区块；已有其他内容保持
  不变。
- 重复执行不会重复追加配置；内容没有变化时不写文件、不创建备份。
- 修改现有文件前会备份到 `~/.my-linux-config-backups/`。
- 如果目标文件与它最新的备份内容相同，不会重复创建备份。
- 备份目录和文件名都包含 `YYYYMMDD-HHMMSS±HHMM-PID` 时间标识。
- 符号链接、目录或损坏的受管理标记不会被强制替换，脚本会提示用户处理。

## 扩展配置

新增 shell 配置时，在 `configs/shell/conf.d/` 添加模块，并将文件名加入
`configs/shell/modules.list`。rc 始终只加载 `init.sh`，不需要为新模块继续修改用户
rc。

仓库以后新增配置时，在目标机器上重新执行同一条安装命令即可；安装器会幂等地应用
新增或变化的内容，不会自动联网更新。

## Locale

执行 `locale charmap`，正常应输出 `UTF-8`。如果系统没有 `en_US.UTF-8`，需要使用
对应 Linux 发行版的工具安装或生成；本脚本不会自动使用 `sudo`。
