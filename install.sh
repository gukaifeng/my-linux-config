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

    if [[ -d "${target}" && ! -L "${target}" ]]; then
        die "${target} 是目录，无法将其替换为配置文件。"
    fi

    if [[ -e "${target}" || -L "${target}" ]]; then
        ensure_backup_dir
        cp -a "${target}" "${BACKUP_DIR}/"
        log "已备份 ${target} 到 ${BACKUP_DIR}/"
    fi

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

main() {
    [[ -n "${HOME:-}" ]] || die 'HOME 环境变量未设置。'

    TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/my-linux-config.XXXXXX")"

    install_config '.tmux.conf' "${HOME}/.tmux.conf"
    install_config '.vimrc' "${HOME}/.vimrc"
    reload_tmux

    if [[ -n "${BACKUP_DIR}" ]]; then
        log "旧配置备份目录：${BACKUP_DIR}"
    fi
    log '全部配置完成。'
}

main "$@"
