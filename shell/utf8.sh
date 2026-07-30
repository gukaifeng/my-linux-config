# Shared UTF-8 settings for Bash and Zsh on remote Linux hosts.

__my_linux_config_utf8_locale=''
__my_linux_config_charmap=''

if command -v locale >/dev/null 2>&1; then
    # Keep the user's current locale when it is already UTF-8. Otherwise,
    # prefer a neutral UTF-8 locale and fall back to common installed names.
    for __my_linux_config_candidate in \
        "${LC_ALL:-}" \
        "${LC_CTYPE:-}" \
        "${LANG:-}" \
        'C.UTF-8' \
        'C.utf8' \
        'en_US.UTF-8' \
        'en_US.utf8' \
        'zh_CN.UTF-8' \
        'zh_CN.utf8'
    do
        [ -n "${__my_linux_config_candidate}" ] || continue
        __my_linux_config_charmap="$(
            LC_ALL="${__my_linux_config_candidate}" locale charmap 2>/dev/null
        )" || __my_linux_config_charmap=''
        case "${__my_linux_config_charmap}" in
            UTF-8|UTF8|utf-8|utf8)
                __my_linux_config_utf8_locale="${__my_linux_config_candidate}"
                break
                ;;
        esac
    done
fi

if [ -n "${__my_linux_config_utf8_locale}" ]; then
    # A non-UTF-8 LC_ALL would override both variables below.
    if [ -n "${LC_ALL:-}" ]; then
        __my_linux_config_charmap="$(
            LC_ALL="${LC_ALL}" locale charmap 2>/dev/null
        )" || __my_linux_config_charmap=''
        case "${__my_linux_config_charmap}" in
            UTF-8|UTF8|utf-8|utf8) ;;
            *) unset LC_ALL ;;
        esac
    fi

    export LANG="${__my_linux_config_utf8_locale}"
    export LC_CTYPE="${__my_linux_config_utf8_locale}"
fi

case "$-" in
    *i*)
        # Tell the Linux TTY line discipline to erase UTF-8 characters as
        # characters rather than as unrelated bytes when the flag is available.
        if [ -t 0 ] && command -v stty >/dev/null 2>&1; then
            stty iutf8 2>/dev/null || true
        fi

        # Bash uses Readline for interactive command-line editing.
        if [ -n "${BASH_VERSION:-}" ] && command -v bind >/dev/null 2>&1; then
            bind 'set input-meta on' 2>/dev/null || true
            bind 'set output-meta on' 2>/dev/null || true
            bind 'set convert-meta off' 2>/dev/null || true
            bind 'set enable-bracketed-paste on' 2>/dev/null || true
        fi
        ;;
esac

unset __my_linux_config_candidate
unset __my_linux_config_charmap
unset __my_linux_config_utf8_locale
