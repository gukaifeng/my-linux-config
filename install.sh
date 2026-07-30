#!/usr/bin/env bash

set -Eeuo pipefail

readonly REPOSITORY="${MY_LINUX_CONFIG_REPOSITORY:-gukaifeng/my-linux-config}"
readonly REF="${MY_LINUX_CONFIG_REF:-main}"
readonly RAW_BASE_URL="${MY_LINUX_CONFIG_RAW_BASE_URL:-https://raw.githubusercontent.com/${REPOSITORY}/${REF}}"

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "${SCRIPT_PATH}" && -f "${SCRIPT_PATH}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd -P)"
fi

TMP_DIR=""
BACKUP_DIR=""

log() {
    printf '[my-linux-config] %s\n' "$*"
}

warn() {
    printf '[my-linux-config] 警告：%s\n' "$*" >&2
}

die() {
    printf '[my-linux-config] 错误：%s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [[ -n "${TMP_DIR}" && -d "${TMP_DIR}" ]]; then
        rm -rf "${TMP_DIR}"
    fi
}

trap cleanup EXIT

fetch_file() {
    local repository_path="$1"
    local destination="$2"
    local local_source=""
    local url="${RAW_BASE_URL}/${repository_path}"

    mkdir -p "$(dirname "${destination}")"

    if [[ -n "${SCRIPT_DIR}" ]]; then
        local_source="${SCRIPT_DIR}/${repository_path}"
    fi

    if [[ -n "${local_source}" && -f "${local_source}" ]]; then
        cp "${local_source}" "${destination}"
    elif command -v curl >/dev/null 2>&1; then
        log "下载 ${repository_path}"
        curl --fail --silent --show-error --location \
            "${url}" --output "${destination}"
    elif command -v wget >/dev/null 2>&1; then
        log "下载 ${repository_path}"
        wget --quiet --output-document="${destination}" "${url}"
    else
        die "需要 curl 或 wget 才能下载配置文件。"
    fi

    [[ -s "${destination}" ]] || die "获取到的 ${repository_path} 为空。"
}

ensure_backup_dir() {
    if [[ -z "${BACKUP_DIR}" ]]; then
        BACKUP_DIR="${HOME}/.my-linux-config-backups/$(date '+%Y%m%d-%H%M%S')"
        if [[ -e "${BACKUP_DIR}" ]]; then
            BACKUP_DIR="${BACKUP_DIR}-$$"
        fi
        mkdir -p "${BACKUP_DIR}"
    fi
}

backup_file() {
    local target="$1"

    ensure_backup_dir
    cp -a "${target}" "${BACKUP_DIR}/"
    log "已备份 ${target} 到 ${BACKUP_DIR}/"
}

install_config() {
    local repository_path="$1"
    local target="$2"
    local staged="${TMP_DIR}/${repository_path}"
    local target_tmp=""

    fetch_file "${repository_path}" "${staged}"

    if [[ -f "${target}" ]] && cmp -s "${staged}" "${target}"; then
        log "无需更新 ${target}"
        return
    fi

    if [[ -L "${target}" ]]; then
        warn "${target} 是符号链接，为避免破坏链接，未自动替换。"
        return
    fi

    if [[ -d "${target}" ]]; then
        die "${target} 是目录，无法将其替换为配置文件。"
    fi

    if [[ -e "${target}" ]]; then
        backup_file "${target}"
    fi

    mkdir -p "$(dirname "${target}")"
    target_tmp="$(mktemp "${target}.my-linux-config.XXXXXX")"
    cp "${staged}" "${target_tmp}" || {
        rm -f "${target_tmp}"
        die "无法准备 ${target}。"
    }
    chmod 0644 "${target_tmp}" || {
        rm -f "${target_tmp}"
        die "无法设置 ${target} 的权限。"
    }
    mv -f "${target_tmp}" "${target}"
    log "已安装 ${target}"
}

ensure_managed_config() {
    local repository_path="$1"
    local target="$2"
    local comment_prefix="$3"
    local config_name="$4"
    local begin_marker="${comment_prefix} >>> my-linux-config >>>"
    local end_marker="${comment_prefix} <<< my-linux-config <<<"
    local staged="${TMP_DIR}/${repository_path}"
    local unmanaged_file=""
    local missing_file=""
    local actual_file=""
    local target_tmp=""
    local begin_count=0
    local end_count=0
    local begin_line=0
    local end_line=0
    local has_replacement=0
    local line=""

    fetch_file "${repository_path}" "${staged}"

    if [[ -L "${target}" ]]; then
        warn "${target} 是符号链接，为避免破坏链接，未自动修改 ${config_name} 配置。"
        return
    fi

    if [[ -d "${target}" ]]; then
        warn "${target} 是目录，无法自动添加 ${config_name} 配置。"
        return
    fi

    if [[ -f "${target}" ]]; then
        begin_count="$(grep -Fxc "${begin_marker}" "${target}" || true)"
        end_count="$(grep -Fxc "${end_marker}" "${target}" || true)"

        if [[ "${begin_count}" -gt 1 || "${end_count}" -gt 1 ||
              "${begin_count}" -ne "${end_count}" ]]; then
            die "${target} 中的 my-linux-config 标记不完整或重复，请先手动检查。"
        fi

        if [[ "${begin_count}" -eq 1 ]]; then
            begin_line="$(grep -nFx "${begin_marker}" "${target}" | cut -d: -f1)"
            end_line="$(grep -nFx "${end_marker}" "${target}" | cut -d: -f1)"
            if [[ "${begin_line}" -ge "${end_line}" ]]; then
                die "${target} 中的 my-linux-config 标记顺序错误，请先手动检查。"
            fi
        fi
    fi

    unmanaged_file="$(mktemp "${TMP_DIR}/unmanaged.XXXXXX")"
    missing_file="$(mktemp "${TMP_DIR}/missing.XXXXXX")"
    actual_file="$(mktemp "${TMP_DIR}/actual.XXXXXX")"

    if [[ -f "${target}" && "${begin_count}" -eq 1 ]]; then
        awk -v begin="${begin_marker}" -v end="${end_marker}" '
            $0 == begin { in_managed_block = 1; next }
            $0 == end { in_managed_block = 0; next }
            !in_managed_block { print }
        ' "${target}" > "${unmanaged_file}"

        awk -v begin="${begin_marker}" -v end="${end_marker}" '
            $0 == begin { in_managed_block = 1; next }
            $0 == end { exit }
            in_managed_block { print }
        ' "${target}" > "${actual_file}"
    elif [[ -f "${target}" ]]; then
        cp "${target}" "${unmanaged_file}"
    fi

    # Only lines that are not already present in the user's own configuration
    # belong in our managed block. This avoids duplicate settings while keeping
    # every line outside the block untouched.
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ -n "${line}" ]] || continue
        if ! grep -Fqx -- "${line}" "${unmanaged_file}" &&
            ! grep -Fqx -- "${line}" "${missing_file}"
        then
            printf '%s\n' "${line}" >> "${missing_file}"
        fi
    done < "${staged}"

    if [[ "${begin_count}" -eq 1 ]] &&
        cmp -s "${missing_file}" "${actual_file}"
    then
        log "无需更新 ${target} 中的 ${config_name} 配置"
        return
    fi

    if [[ "${begin_count}" -eq 0 && ! -s "${missing_file}" ]]; then
        log "${target} 已包含全部 ${config_name} 配置，无需修改"
        return
    fi

    if [[ -f "${target}" ]]; then
        backup_file "${target}"
    fi

    mkdir -p "$(dirname "${target}")"
    target_tmp="$(mktemp "${target}.my-linux-config.XXXXXX")"

    if [[ "${begin_count}" -eq 1 ]]; then
        if [[ -s "${missing_file}" ]]; then
            has_replacement=1
        fi
        awk \
            -v begin="${begin_marker}" \
            -v end="${end_marker}" \
            -v replacement="${missing_file}" \
            -v has_replacement="${has_replacement}" '
            $0 == begin {
                if (has_replacement == 1) {
                    print begin
                    while ((getline replacement_line < replacement) > 0) {
                        print replacement_line
                    }
                    close(replacement)
                    print end
                }
                in_managed_block = 1
                next
            }
            $0 == end {
                in_managed_block = 0
                next
            }
            !in_managed_block { print }
        ' "${target}" > "${target_tmp}"
        chmod --reference="${target}" "${target_tmp}" 2>/dev/null ||
            chmod 0644 "${target_tmp}"
    else
        if [[ -f "${target}" ]]; then
            cp -p "${target}" "${target_tmp}"
        else
            chmod 0644 "${target_tmp}"
        fi

        if [[ -s "${target_tmp}" ]]; then
            if [[ -n "$(tail -c 1 "${target_tmp}")" ]]; then
                printf '\n' >> "${target_tmp}"
            fi
            printf '\n' >> "${target_tmp}"
        fi

        printf '%s\n' "${begin_marker}" >> "${target_tmp}"
        while IFS= read -r line || [[ -n "${line}" ]]; do
            printf '%s\n' "${line}" >> "${target_tmp}"
        done < "${missing_file}"
        printf '%s\n' "${end_marker}" >> "${target_tmp}"
    fi

    mv -f "${target_tmp}" "${target}"
    log "已合并 ${config_name} 配置到 ${target}"
}

shell_file_loads() {
    local target="$1"
    local settings_path="$2"

    awk -v dot_command=". \"\$HOME/${settings_path}\"" \
        -v source_command="source \"\$HOME/${settings_path}\"" '
        {
            line = $0
            sub(/^[[:space:]]*/, "", line)
            sub(/[[:space:]]*$/, "", line)
            if (line == dot_command || line == source_command) {
                found = 1
            }
        }
        END { exit(found ? 0 : 1) }
    ' "${target}"
}

ensure_shell_loader() {
    local target="$1"
    local begin_marker='# >>> my-linux-config >>>'
    local end_marker='# <<< my-linux-config <<<'
    local utf8_condition_line='if [ -r "$HOME/.config/my-linux-config/shell/utf8.sh" ]; then'
    local utf8_source_line='    . "$HOME/.config/my-linux-config/shell/utf8.sh"'
    local codex_condition_line='if [ -r "$HOME/.config/my-linux-config/shell/codex.sh" ]; then'
    local codex_source_line='    . "$HOME/.config/my-linux-config/shell/codex.sh"'
    local unmanaged_file=""
    local expected_file=""
    local actual_file=""
    local begin_count=0
    local end_count=0
    local begin_line=0
    local end_line=0
    local need_utf8=1
    local need_codex=1
    local target_tmp=""

    if [[ -L "${target}" ]]; then
        warn "${target} 是符号链接，为避免破坏链接，未自动修改。请手动加载 Bash/Zsh 配置。"
        return
    fi

    if [[ -d "${target}" ]]; then
        warn "${target} 是目录，无法自动添加 Bash/Zsh 配置。"
        return
    fi

    if [[ -f "${target}" ]]; then
        begin_count="$(grep -Fxc "${begin_marker}" "${target}" || true)"
        end_count="$(grep -Fxc "${end_marker}" "${target}" || true)"

        if [[ "${begin_count}" -gt 1 || "${end_count}" -gt 1 ||
              "${begin_count}" -ne "${end_count}" ]]; then
            die "${target} 中的 my-linux-config 标记不完整或重复，请先手动检查。"
        fi

        if [[ "${begin_count}" -eq 1 ]]; then
            begin_line="$(grep -nFx "${begin_marker}" "${target}" | cut -d: -f1)"
            end_line="$(grep -nFx "${end_marker}" "${target}" | cut -d: -f1)"
            if [[ "${begin_line}" -ge "${end_line}" ]]; then
                die "${target} 中的 my-linux-config 标记顺序错误，请先手动检查。"
            fi
        fi
    fi

    unmanaged_file="$(mktemp "${TMP_DIR}/shell-unmanaged.XXXXXX")"
    expected_file="$(mktemp "${TMP_DIR}/shell-expected.XXXXXX")"
    actual_file="$(mktemp "${TMP_DIR}/shell-actual.XXXXXX")"

    if [[ -f "${target}" && "${begin_count}" -eq 1 ]]; then
        awk -v begin="${begin_marker}" -v end="${end_marker}" '
            $0 == begin { in_managed_block = 1; next }
            $0 == end { in_managed_block = 0; next }
            !in_managed_block { print }
        ' "${target}" > "${unmanaged_file}"

        sed -n "${begin_line},${end_line}p" "${target}" > "${actual_file}"
    elif [[ -f "${target}" ]]; then
        cp "${target}" "${unmanaged_file}"
    fi

    if shell_file_loads \
        "${unmanaged_file}" \
        '.config/my-linux-config/shell/utf8.sh'
    then
        need_utf8=0
    fi

    if shell_file_loads \
        "${unmanaged_file}" \
        '.config/my-linux-config/shell/codex.sh'
    then
        need_codex=0
    fi

    if [[ "${need_utf8}" -eq 1 || "${need_codex}" -eq 1 ]]; then
        printf '%s\n' "${begin_marker}" >> "${expected_file}"
        if [[ "${need_utf8}" -eq 1 ]]; then
            printf '%s\n%s\n%s\n' \
                "${utf8_condition_line}" \
                "${utf8_source_line}" \
                'fi' \
                >> "${expected_file}"
        fi
        if [[ "${need_codex}" -eq 1 ]]; then
            printf '%s\n%s\n%s\n' \
                "${codex_condition_line}" \
                "${codex_source_line}" \
                'fi' \
                >> "${expected_file}"
        fi
        printf '%s\n' "${end_marker}" >> "${expected_file}"
    fi

    if [[ "${begin_count}" -eq 1 ]] &&
        cmp -s "${expected_file}" "${actual_file}"
    then
        log "无需更新 ${target} 中的 Bash/Zsh 配置加载项"
        return
    fi

    if [[ "${begin_count}" -eq 0 && ! -s "${expected_file}" ]]; then
        log "${target} 已加载全部 Bash/Zsh 配置，无需修改"
        return
    fi

    if [[ -f "${target}" ]]; then
        backup_file "${target}"
    fi

    target_tmp="$(mktemp "${target}.my-linux-config.XXXXXX")"
    if [[ "${begin_count}" -eq 1 ]]; then
        awk \
            -v begin="${begin_marker}" \
            -v end="${end_marker}" \
            -v replacement="${expected_file}" '
            $0 == begin {
                while ((getline replacement_line < replacement) > 0) {
                    print replacement_line
                }
                close(replacement)
                in_managed_block = 1
                next
            }
            $0 == end {
                in_managed_block = 0
                next
            }
            !in_managed_block { print }
        ' "${target}" > "${target_tmp}"
        chmod --reference="${target}" "${target_tmp}" 2>/dev/null ||
            chmod 0644 "${target_tmp}"
    else
        if [[ -f "${target}" ]]; then
            cp -p "${target}" "${target_tmp}"
        else
            chmod 0644 "${target_tmp}"
        fi

        if [[ -s "${target_tmp}" ]]; then
            if [[ -n "$(tail -c 1 "${target_tmp}")" ]]; then
                printf '\n' >> "${target_tmp}"
            fi
            printf '\n' >> "${target_tmp}"
        fi
        while IFS= read -r line || [[ -n "${line}" ]]; do
            printf '%s\n' "${line}" >> "${target_tmp}"
        done < "${expected_file}"
    fi

    mv -f "${target_tmp}" "${target}"
    log "已在 ${target} 中启用 Bash/Zsh 配置"
}

apply_installed_shell_settings() {
    local settings_file="${HOME}/.config/my-linux-config/shell/utf8.sh"
    local charmap=""

    if [[ ! -r "${settings_file}" ]]; then
        warn "无法读取 ${settings_file}，当前 TTY 设置未自动应用。"
        return
    fi

    # This updates the installer process and, through /dev/tty, any TTY setting
    # that can safely take effect immediately. A child process cannot export
    # variables back into its parent shell, so a parent-shell command is shown
    # separately at the end.
    # shellcheck source=/dev/null
    . "${settings_file}"
    log '已应用当前安装进程可直接设置的 UTF-8 和 Linux TTY 配置'

    if command -v locale >/dev/null 2>&1; then
        charmap="$(locale charmap 2>/dev/null)" || charmap=""
        case "${charmap}" in
            UTF-8|UTF8|utf-8|utf8)
                log "当前安装进程字符集：${charmap}"
                ;;
            *)
                warn 'en_US.UTF-8 未能生效；请执行 locale -a 确认远端 Linux 已安装该 locale。'
                ;;
        esac
    fi
}

reload_tmux() {
    local tmux_error=""

    if [[ "${MY_LINUX_CONFIG_SKIP_TMUX_RELOAD:-0}" == "1" ]]; then
        log "已按要求跳过 tmux 配置重载"
        return
    fi

    if ! command -v tmux >/dev/null 2>&1; then
        warn "未安装 tmux；配置会在安装 tmux 后自动生效。"
        return
    fi

    if tmux_error="$(tmux source-file "${HOME}/.tmux.conf" 2>&1)"; then
        log "已执行 tmux source-file ${HOME}/.tmux.conf"
    else
        warn "未能重载 tmux（通常是因为当前没有运行中的 tmux server）；新会话仍会自动读取配置。"
        if [[ -n "${tmux_error}" ]]; then
            printf '[tmux] %s\n' "${tmux_error}" >&2
        fi
    fi
}

show_activation_instructions() {
    printf '\n'
    log '当前 Bash/Zsh 立即生效命令（README 的完整一键命令会自动执行）：'
    printf '  . "$HOME/.config/my-linux-config/shell/utf8.sh" && . "$HOME/.config/my-linux-config/shell/codex.sh"\n'
    log '如果当前已有打开的 Vim，请在每个 Vim 中执行：'
    printf '  :source ~/.vimrc\n'
}

main() {
    [[ -n "${HOME:-}" ]] || die 'HOME 环境变量未设置。'

    TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/my-linux-config.XXXXXX")"

    ensure_managed_config '.tmux.conf' "${HOME}/.tmux.conf" '#' 'tmux'
    ensure_managed_config '.vimrc' "${HOME}/.vimrc" '"' 'Vim'
    install_config 'shell/utf8.sh' \
        "${HOME}/.config/my-linux-config/shell/utf8.sh"
    install_config 'shell/codex.sh' \
        "${HOME}/.config/my-linux-config/shell/codex.sh"
    ensure_shell_loader "${HOME}/.bashrc"
    ensure_shell_loader "${HOME}/.zshrc"
    apply_installed_shell_settings
    reload_tmux

    if [[ -n "${BACKUP_DIR}" ]]; then
        log "旧配置备份目录：${BACKUP_DIR}"
    fi
    log '全部配置完成。'
    show_activation_instructions
}

main "$@"
