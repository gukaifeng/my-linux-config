# Shared UTF-8 settings for Bash and Zsh on remote Linux hosts.

export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8

# Apply the Linux TTY setting even when install.sh is reading from a pipe.
# /dev/tty still refers to the controlling terminal when one is available.
if command -v stty >/dev/null 2>&1; then
    if [ -t 0 ]; then
        stty iutf8 2>/dev/null || true
    elif [ -c /dev/tty ]; then
        stty iutf8 2>/dev/null < /dev/tty || true
    fi
fi

case "$-" in
    *i*)
        # Bash uses Readline for interactive command-line editing.
        if [ -n "${BASH_VERSION:-}" ] && command -v bind >/dev/null 2>&1; then
            bind 'set input-meta on' 2>/dev/null || true
            bind 'set output-meta on' 2>/dev/null || true
            bind 'set convert-meta off' 2>/dev/null || true
            bind 'set enable-bracketed-paste on' 2>/dev/null || true
        fi
        ;;
esac
