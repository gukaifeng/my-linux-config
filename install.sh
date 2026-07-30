#!/usr/bin/env bash

set -eu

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
BACKUP_RUN_ID=""
SELECTED_USER_SHELL=""
SELECTED_USER_SHELL_NAME=""
OUT_RESET=""
OUT_BOLD=""
OUT_DIM=""
OUT_CYAN=""
OUT_GREEN=""
ERR_RESET=""
ERR_YELLOW=""
ERR_RED=""

init_output_style() {
    if [[ -t 1 && "${TERM:-dumb}" != "dumb" &&
          "${NO_COLOR+x}" != "x" ]]; then
        OUT_RESET=$'\033[0m'
        OUT_BOLD=$'\033[1m'
        OUT_DIM=$'\033[2m'
        OUT_CYAN=$'\033[36m'
        OUT_GREEN=$'\033[32m'
    fi

    if [[ -t 2 && "${TERM:-dumb}" != "dumb" &&
          "${NO_COLOR+x}" != "x" ]]; then
        ERR_RESET=$'\033[0m'
        ERR_YELLOW=$'\033[33m'
        ERR_RED=$'\033[31m'
    fi
}

log() {
    printf '  %b->%b %s\n' "${OUT_CYAN}" "${OUT_RESET}" "$*"
}

warn() {
    printf '  %b[WARN]%b %s\n' \
        "${ERR_YELLOW}" "${ERR_RESET}" "$*" >&2
}

die() {
    printf '  %b[ERROR]%b %s\n' \
        "${ERR_RED}" "${ERR_RESET}" "$*" >&2
    exit 1
}

print_banner() {
    printf '\n%b%bmy-linux-config%b\n' \
        "${OUT_BOLD}" "${OUT_CYAN}" "${OUT_RESET}"
    printf '%b远端 Linux 配置安装器%b\n' \
        "${OUT_DIM}" "${OUT_RESET}"
}

section() {
    printf '\n%b==>%b %b%s%b\n' \
        "${OUT_CYAN}" "${OUT_RESET}" \
        "${OUT_BOLD}" "$*" "${OUT_RESET}"
}

success() {
    printf '\n  %b[OK]%b %b%s%b\n' \
        "${OUT_GREEN}" "${OUT_RESET}" \
        "${OUT_BOLD}" "$*" "${OUT_RESET}"
}

format_path() {
    local path="$1"

    case "${path}" in
        "${HOME}")
            printf '~'
            ;;
        "${HOME}/"*)
            printf '~/%s' "${path#"${HOME}/"}"
            ;;
        *)
            printf '%s' "${path}"
            ;;
    esac
}

shell_name_from_path() {
    local shell_path="$1"
    local shell_name="${shell_path##*/}"

    shell_name="${shell_name#-}"
    case "${shell_name}" in
        bash|zsh)
            printf '%s' "${shell_name}"
            ;;
        *)
            return 1
            ;;
    esac
}

detect_user_shell() {
    local candidate=""
    local detected_shell=""
    local user_name=""

    candidate="${SHELL:-}"
    if [[ -n "${candidate}" ]] &&
        detected_shell="$(shell_name_from_path "${candidate}")"
    then
        printf '%s' "${detected_shell}"
        return
    fi

    user_name="$(id -un 2>/dev/null || true)"
    if [[ -n "${user_name}" ]] && command -v getent >/dev/null 2>&1; then
        candidate="$(
            getent passwd "${user_name}" 2>/dev/null |
                awk -F: 'NR == 1 { print $7; exit }'
        )"
        if [[ -n "${candidate}" ]] &&
            detected_shell="$(shell_name_from_path "${candidate}")"
        then
            printf '%s' "${detected_shell}"
            return
        fi
    fi

    if [[ -n "${user_name}" && -r /etc/passwd ]]; then
        candidate="$(
            awk -F: -v user="${user_name}" '
                $1 == user { print $7; exit }
            ' /etc/passwd
        )"
        if [[ -n "${candidate}" ]] &&
            detected_shell="$(shell_name_from_path "${candidate}")"
        then
            printf '%s' "${detected_shell}"
            return
        fi
    fi

    return 1
}

choose_user_shell() {
    local detected_shell=""
    local detected_shell_name="无法检测"
    local requested_shell="${MY_LINUX_CONFIG_SHELL:-}"
    local selection=""
    local selection_mode=""

    if detected_shell="$(detect_user_shell)"; then
        case "${detected_shell}" in
            bash)
                detected_shell_name='Bash'
                ;;
            zsh)
                detected_shell_name='Zsh'
                ;;
        esac
    fi

    section '选择 Shell'

    if [[ -n "${requested_shell}" ]]; then
        if [[ "${requested_shell}" == "auto" ]]; then
            [[ -n "${detected_shell}" ]] ||
                die '无法自动检测 Bash 或 Zsh，请将 MY_LINUX_CONFIG_SHELL 设置为 bash 或 zsh。'
            SELECTED_USER_SHELL="${detected_shell}"
            SELECTED_USER_SHELL_NAME="${detected_shell_name}"
            log "MY_LINUX_CONFIG_SHELL=auto，自动检测结果为 ${SELECTED_USER_SHELL_NAME}"
            return
        fi

        if SELECTED_USER_SHELL="$(
            shell_name_from_path "${requested_shell}"
        )"; then
            case "${SELECTED_USER_SHELL}" in
                bash)
                    SELECTED_USER_SHELL_NAME='Bash'
                    ;;
                zsh)
                    SELECTED_USER_SHELL_NAME='Zsh'
                    ;;
            esac
            log "已通过 MY_LINUX_CONFIG_SHELL 选择 ${SELECTED_USER_SHELL_NAME}"
            return
        fi

        die "MY_LINUX_CONFIG_SHELL 只支持 bash、zsh 或 auto，当前值：${requested_shell}"
    fi

    if [[ -t 1 && -r /dev/tty ]] && exec 3</dev/tty; then
        printf '  1) Bash %b（默认）%b\n' \
            "${OUT_DIM}" "${OUT_RESET}"
        printf '  2) Zsh\n'
        printf '  3) 自动检测 %b（检测结果：%s）%b\n' \
            "${OUT_DIM}" "${detected_shell_name}" "${OUT_RESET}"

        while true; do
            printf '  请选择 [1]: '
            if ! IFS= read -r selection <&3; then
                printf '\n'
                selection=""
            fi

            case "${selection}" in
                ''|1|bash|Bash|BASH)
                    SELECTED_USER_SHELL='bash'
                    SELECTED_USER_SHELL_NAME='Bash'
                    selection_mode='manual'
                    break
                    ;;
                2|zsh|Zsh|ZSH)
                    SELECTED_USER_SHELL='zsh'
                    SELECTED_USER_SHELL_NAME='Zsh'
                    selection_mode='manual'
                    break
                    ;;
                3|auto|Auto|AUTO)
                    if [[ -z "${detected_shell}" ]]; then
                        warn '当前无法自动检测，请选择 Bash 或 Zsh。'
                        continue
                    fi
                    SELECTED_USER_SHELL="${detected_shell}"
                    SELECTED_USER_SHELL_NAME="${detected_shell_name}"
                    selection_mode='auto'
                    break
                    ;;
                *)
                    warn '无效选项，请输入 1、2、3，或直接按 Enter。'
                    ;;
            esac
        done
        exec 3<&-

        if [[ "${selection_mode}" == "auto" ]]; then
            log "已按自动检测结果选择 ${SELECTED_USER_SHELL_NAME}"
        else
            log "已选择 ${SELECTED_USER_SHELL_NAME}"
        fi
        return
    fi

    SELECTED_USER_SHELL='bash'
    SELECTED_USER_SHELL_NAME='Bash'
    log '当前没有交互式终端，使用默认选项 Bash'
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
    local timestamp=""
    local suffix=0

    if [[ -z "${BACKUP_DIR}" ]]; then
        timestamp="$(date '+%Y%m%d-%H%M%S%z')"
        BACKUP_RUN_ID="${timestamp}-$$"
        BACKUP_DIR="${HOME}/.my-linux-config-backups/${BACKUP_RUN_ID}"
        while [[ -e "${BACKUP_DIR}" ]]; do
            suffix=$((suffix + 1))
            BACKUP_RUN_ID="${timestamp}-$$-${suffix}"
            BACKUP_DIR="${HOME}/.my-linux-config-backups/${BACKUP_RUN_ID}"
        done
        mkdir -p "${BACKUP_DIR}"
    fi
}

find_latest_backup() {
    local relative_path="$1"
    local backup_root="${HOME}/.my-linux-config-backups"
    local run_dir=""
    local run_id=""
    local candidate=""
    local latest_run_dir=""
    local latest_run_id=""
    local latest_backup=""

    [[ -d "${backup_root}" ]] || return 1

    for run_dir in "${backup_root}"/*; do
        [[ -d "${run_dir}" ]] || continue

        run_id="${run_dir##*/}"
        candidate="${run_dir}/${relative_path}.${run_id}.bak"
        [[ -f "${candidate}" ]] || continue

        if [[ -z "${latest_run_dir}" ||
              "${run_dir}" -nt "${latest_run_dir}" ]]; then
            latest_run_dir="${run_dir}"
            latest_run_id="${run_id}"
            latest_backup="${candidate}"
        elif [[ ! "${latest_run_dir}" -nt "${run_dir}" &&
                "${run_id}" > "${latest_run_id}" ]]; then
            # Fall back to the timestamped run ID when the filesystem records
            # both directories with the same modification time.
            latest_run_dir="${run_dir}"
            latest_run_id="${run_id}"
            latest_backup="${candidate}"
        fi
    done

    [[ -n "${latest_backup}" ]] || return 1
    printf '%s' "${latest_backup}"
}

backup_file() {
    local target="$1"
    local relative_path=""
    local backup_path=""
    local latest_backup=""
    local target_display=""
    local backup_display=""

    case "${target}" in
        "${HOME}/"*)
            relative_path="${target#"${HOME}/"}"
            ;;
        *)
            relative_path="$(basename "${target}")"
            ;;
    esac

    target_display="$(format_path "${target}")"
    if latest_backup="$(find_latest_backup "${relative_path}")" &&
        cmp -s "${target}" "${latest_backup}"
    then
        log "${target_display} 与最新备份相同，已跳过重复备份"
        return
    fi

    ensure_backup_dir
    backup_path="${BACKUP_DIR}/${relative_path}.${BACKUP_RUN_ID}.bak"
    mkdir -p "$(dirname "${backup_path}")"
    cp -a "${target}" "${backup_path}"
    backup_display="$(format_path "${backup_path}")"
    log "已备份 ${target_display} -> ${backup_display}"
}

install_staged_config() {
    local staged="$1"
    local target="$2"
    local target_display=""
    local target_tmp=""

    target_display="$(format_path "${target}")"

    if [[ -f "${target}" ]] && cmp -s "${staged}" "${target}"; then
        log "${target_display} 无需更新"
        return
    fi

    if [[ -L "${target}" ]]; then
        die "${target_display} 是符号链接；为避免破坏链接，未自动替换。请先手动检查该项目专用路径。"
    fi

    if [[ -d "${target}" ]]; then
        die "${target_display} 是目录，无法将其替换为配置文件。"
    fi

    if [[ -e "${target}" ]]; then
        backup_file "${target}"
    fi

    mkdir -p "$(dirname "${target}")"
    target_tmp="$(mktemp "${target}.my-linux-config.XXXXXX")"
    cp "${staged}" "${target_tmp}" || {
        rm -f "${target_tmp}"
        die "无法准备 ${target_display}。"
    }
    chmod 0644 "${target_tmp}" || {
        rm -f "${target_tmp}"
        die "无法设置 ${target_display} 的权限。"
    }
    mv -f "${target_tmp}" "${target}"
    log "已安装 ${target_display}"
}

install_config() {
    local repository_path="$1"
    local target="$2"
    local staged="${TMP_DIR}/${repository_path}"

    fetch_file "${repository_path}" "${staged}"
    install_staged_config "${staged}" "${target}"
}

install_shell_configs() {
    local manifest_repository_path='configs/shell/modules.list'
    local init_repository_path='configs/shell/init.sh'
    local manifest_staged="${TMP_DIR}/${manifest_repository_path}"
    local init_staged="${TMP_DIR}/${init_repository_path}"
    local shell_target_dir="${HOME}/.config/my-linux-config/shell"
    local module=""
    local existing_module=""
    local duplicate=0
    local module_count=0
    local -a modules=()

    # Download and validate the complete shell module set before changing any
    # installed shell file. modules.list is switched last, so a failed update
    # cannot make init.sh reference a module that was not installed.
    fetch_file "${manifest_repository_path}" "${manifest_staged}"
    while IFS= read -r module || [[ -n "${module}" ]]; do
        case "${module}" in
            ''|'#'*)
                continue
                ;;
            *[!A-Za-z0-9._-]*)
                die "configs/shell/modules.list 中存在无效模块名：${module}"
                ;;
        esac
        case "${module}" in
            *.sh)
                ;;
            *)
                die "shell 模块文件必须以 .sh 结尾：${module}"
                ;;
        esac

        duplicate=0
        if [[ "${module_count}" -gt 0 ]]; then
            for existing_module in "${modules[@]}"; do
                if [[ "${existing_module}" == "${module}" ]]; then
                    duplicate=1
                    break
                fi
            done
        fi
        [[ "${duplicate}" -eq 0 ]] ||
            die "configs/shell/modules.list 中存在重复模块：${module}"

        modules+=("${module}")
        module_count=$((module_count + 1))
    done < "${manifest_staged}"

    [[ "${module_count}" -gt 0 ]] ||
        die 'configs/shell/modules.list 中没有可安装的 shell 模块。'

    fetch_file "${init_repository_path}" "${init_staged}"
    for module in "${modules[@]}"; do
        fetch_file \
            "configs/shell/conf.d/${module}" \
            "${TMP_DIR}/configs/shell/conf.d/${module}"
    done

    for module in "${modules[@]}"; do
        install_staged_config \
            "${TMP_DIR}/configs/shell/conf.d/${module}" \
            "${shell_target_dir}/conf.d/${module}"
    done
    install_staged_config "${init_staged}" "${shell_target_dir}/init.sh"
    install_staged_config "${manifest_staged}" "${shell_target_dir}/modules.list"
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
    local target_display=""

    fetch_file "${repository_path}" "${staged}"
    target_display="$(format_path "${target}")"

    if [[ -L "${target}" ]]; then
        warn "${target_display} 是符号链接，为避免破坏链接，未自动修改 ${config_name} 配置。"
        return
    fi

    if [[ -d "${target}" ]]; then
        warn "${target_display} 是目录，无法自动添加 ${config_name} 配置。"
        return
    fi

    if [[ -f "${target}" ]]; then
        begin_count="$(grep -Fxc "${begin_marker}" "${target}" || true)"
        end_count="$(grep -Fxc "${end_marker}" "${target}" || true)"

        if [[ "${begin_count}" -gt 1 || "${end_count}" -gt 1 ||
              "${begin_count}" -ne "${end_count}" ]]; then
            die "${target_display} 中的 my-linux-config 标记不完整或重复，请先手动检查。"
        fi

        if [[ "${begin_count}" -eq 1 ]]; then
            begin_line="$(grep -nFx "${begin_marker}" "${target}" | cut -d: -f1)"
            end_line="$(grep -nFx "${end_marker}" "${target}" | cut -d: -f1)"
            if [[ "${begin_line}" -ge "${end_line}" ]]; then
                die "${target_display} 中的 my-linux-config 标记顺序错误，请先手动检查。"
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
        log "${target_display} 中的 ${config_name} 配置无需更新"
        return
    fi

    if [[ "${begin_count}" -eq 0 && ! -s "${missing_file}" ]]; then
        log "${target_display} 已包含全部 ${config_name} 配置"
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
    log "已合并 ${config_name} 配置到 ${target_display}"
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
    local bash_only="${2:-0}"
    local loader_name="${3:-Bash/Zsh}"
    local enable_loader="${4:-1}"
    local begin_marker='# >>> my-linux-config >>>'
    local end_marker='# <<< my-linux-config <<<'
    local condition_line='if [ -r "$HOME/.config/my-linux-config/shell/init.sh" ]; then'
    local bash_condition_line='if [ -n "${BASH_VERSION:-}" ] && [ -r "$HOME/.config/my-linux-config/shell/init.sh" ]; then'
    local source_line='    . "$HOME/.config/my-linux-config/shell/init.sh"'
    local unmanaged_file=""
    local expected_file=""
    local actual_file=""
    local begin_count=0
    local end_count=0
    local begin_line=0
    local end_line=0
    local need_loader=1
    local target_tmp=""
    local target_display=""

    target_display="$(format_path "${target}")"

    if [[ -L "${target}" ]]; then
        if [[ "${enable_loader}" -eq 1 ]]; then
            warn "${target_display} 是符号链接，为避免破坏链接，未自动添加 ${loader_name} 加载项。"
        fi
        return
    fi

    if [[ -d "${target}" ]]; then
        if [[ "${enable_loader}" -eq 1 ]]; then
            warn "${target_display} 是目录，无法自动添加 ${loader_name} 加载项。"
        fi
        return
    fi

    if [[ -f "${target}" ]]; then
        begin_count="$(grep -Fxc "${begin_marker}" "${target}" || true)"
        end_count="$(grep -Fxc "${end_marker}" "${target}" || true)"

        if [[ "${begin_count}" -gt 1 || "${end_count}" -gt 1 ||
              "${begin_count}" -ne "${end_count}" ]]; then
            if [[ "${enable_loader}" -eq 0 ]]; then
                warn "${target_display} 中的旧 my-linux-config 标记不完整或重复，未自动清理。"
                return
            fi
            die "${target_display} 中的 my-linux-config 标记不完整或重复，请先手动检查。"
        fi

        if [[ "${begin_count}" -eq 1 ]]; then
            begin_line="$(grep -nFx "${begin_marker}" "${target}" | cut -d: -f1)"
            end_line="$(grep -nFx "${end_marker}" "${target}" | cut -d: -f1)"
            if [[ "${begin_line}" -ge "${end_line}" ]]; then
                if [[ "${enable_loader}" -eq 0 ]]; then
                    warn "${target_display} 中的旧 my-linux-config 标记顺序错误，未自动清理。"
                    return
                fi
                die "${target_display} 中的 my-linux-config 标记顺序错误，请先手动检查。"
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

    if [[ "${enable_loader}" -eq 1 ]]; then
        if shell_file_loads \
            "${unmanaged_file}" \
            '.config/my-linux-config/shell/init.sh'
        then
            need_loader=0
        fi

        if [[ "${need_loader}" -eq 1 ]]; then
            printf '%s\n' "${begin_marker}" >> "${expected_file}"
            if [[ "${bash_only}" -eq 1 ]]; then
                printf '%s\n' "${bash_condition_line}" >> "${expected_file}"
            else
                printf '%s\n' "${condition_line}" >> "${expected_file}"
            fi
            printf '%s\n%s\n' \
                "${source_line}" \
                'fi' \
                >> "${expected_file}"
            printf '%s\n' "${end_marker}" >> "${expected_file}"
        fi
    fi

    if [[ "${begin_count}" -eq 1 ]] &&
        cmp -s "${expected_file}" "${actual_file}"
    then
        log "${target_display} 中的 ${loader_name} 加载项无需更新"
        return
    fi

    if [[ "${begin_count}" -eq 0 && ! -s "${expected_file}" ]]; then
        if [[ "${enable_loader}" -eq 1 ]]; then
            log "${target_display} 已加载 ${loader_name} 配置"
        fi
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
    if [[ "${enable_loader}" -eq 1 ]]; then
        log "已在 ${target_display} 中启用 ${loader_name} 配置"
    else
        log "已从 ${target_display} 移除旧的 ${loader_name} 加载区块"
    fi
}

ensure_bash_login_loader() {
    local target=""
    local bash_only=0

    # Login Bash reads only the first existing file in this order. Do not
    # create .bash_profile unconditionally, because doing so could stop an
    # existing .profile from being read.
    if [[ -e "${HOME}/.bash_profile" || -L "${HOME}/.bash_profile" ]]; then
        target="${HOME}/.bash_profile"
    elif [[ -e "${HOME}/.bash_login" || -L "${HOME}/.bash_login" ]]; then
        target="${HOME}/.bash_login"
    else
        target="${HOME}/.profile"
        bash_only=1
    fi

    ensure_shell_loader "${target}" "${bash_only}" 'Bash 登录 shell'
}

remove_bash_loaders() {
    local target=""

    for target in \
        "${HOME}/.bashrc" \
        "${HOME}/.bash_profile" \
        "${HOME}/.bash_login" \
        "${HOME}/.profile"
    do
        if [[ -e "${target}" || -L "${target}" ]]; then
            ensure_shell_loader "${target}" 0 'Bash' 0
        fi
    done
}

remove_zsh_loader() {
    local target="${HOME}/.zshrc"

    if [[ -e "${target}" || -L "${target}" ]]; then
        ensure_shell_loader "${target}" 0 'Zsh' 0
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
        log '已执行 tmux source-file ~/.tmux.conf'
    else
        warn "未能重载 tmux（通常是因为当前没有运行中的 tmux server）；新会话仍会自动读取配置。"
        if [[ -n "${tmux_error}" ]]; then
            printf '    %b%s%b\n' \
                "${ERR_RED}" "${tmux_error}" "${ERR_RESET}" >&2
        fi
    fi
}

show_activation_instructions() {
    section '当前 shell 生效'
    printf '  %b. "$HOME/.config/my-linux-config/shell/init.sh"%b\n' \
        "${OUT_GREEN}" "${OUT_RESET}"
}

main() {
    local user_shell=""
    local user_shell_name=""

    init_output_style
    print_banner

    [[ -n "${HOME:-}" ]] || die 'HOME 环境变量未设置。'
    choose_user_shell
    user_shell="${SELECTED_USER_SHELL}"
    user_shell_name="${SELECTED_USER_SHELL_NAME}"

    TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/my-linux-config.XXXXXX")"

    section 'tmux'
    ensure_managed_config \
        'configs/tmux/tmux.conf' \
        "${HOME}/.tmux.conf" \
        '#' \
        'tmux'

    section 'Vim'
    ensure_managed_config \
        'configs/vim/vimrc' \
        "${HOME}/.vimrc" \
        '"' \
        'Vim'

    section "Shell (${user_shell_name})"
    install_shell_configs
    case "${user_shell}" in
        bash)
            ensure_shell_loader "${HOME}/.bashrc" 0 'Bash'
            ensure_bash_login_loader
            remove_zsh_loader
            ;;
        zsh)
            ensure_shell_loader "${HOME}/.zshrc" 0 'Zsh'
            remove_bash_loaders
            ;;
    esac

    section '重载'
    reload_tmux

    if [[ -n "${BACKUP_DIR}" ]]; then
        log "旧配置备份目录：$(format_path "${BACKUP_DIR}")"
    fi

    success '全部配置完成'
    show_activation_instructions
    printf '\n'
}

main "$@"
