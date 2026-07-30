# Stable Bash/Zsh entry point installed by my-linux-config.

_my_linux_config_shell_dir="$HOME/.config/my-linux-config/shell"
_my_linux_config_modules_file="${_my_linux_config_shell_dir}/modules.list"

if [ -r "${_my_linux_config_modules_file}" ]; then
    while IFS= read -r _my_linux_config_module || \
        [ -n "${_my_linux_config_module}" ]; do
        case "${_my_linux_config_module}" in
            ''|'#'*)
                continue
                ;;
            *[!A-Za-z0-9._-]*)
                printf '[my-linux-config] 警告：忽略无效的 shell 模块名：%s\n' \
                    "${_my_linux_config_module}" >&2
                continue
                ;;
        esac

        _my_linux_config_module_path="${_my_linux_config_shell_dir}/conf.d"
        _my_linux_config_module_path="${_my_linux_config_module_path}/${_my_linux_config_module}"
        if [ -r "${_my_linux_config_module_path}" ]; then
            . "${_my_linux_config_module_path}"
        else
            printf '[my-linux-config] 警告：无法读取 shell 模块：%s\n' \
                "${_my_linux_config_module_path}" >&2
        fi
    done < "${_my_linux_config_modules_file}"
fi

unset _my_linux_config_module
unset _my_linux_config_module_path
unset _my_linux_config_modules_file
unset _my_linux_config_shell_dir
