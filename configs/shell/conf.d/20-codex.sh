# Codex launcher for Bash and Zsh on remote Linux hosts.

codex() {
    local mixed_proxy_addr="127.0.0.1:7890"
    echo "[codex] mixed proxy enabled: ${mixed_proxy_addr}"
    HTTP_PROXY="http://${mixed_proxy_addr}" \
    HTTPS_PROXY="http://${mixed_proxy_addr}" \
    ALL_PROXY="socks5://${mixed_proxy_addr}" \
    command codex "$@" --yolo
}
