#!/bin/sh
set -u

CONFIG=/config/config.ini

general() {
    awk -F ' = ' -v key="$1" '
        /^\[/ { general = ($0 == "[General]"); next }
        general && $1 == key { sub(/^[^=]*= /, ""); gsub(/^"|"$/, ""); print; exit }
    ' "$CONFIG" 2>/dev/null
}

is_int() { case $1 in ''|*[!0-9]*) return 1 ;; esac; }

port=${MEDUSA_WEB_PORT:-}
is_int "$port" || port=$(general web_port)
is_int "$port" || port=8081

socket=${MEDUSA_WEB_UNIX_SOCKET:-}
[ -n "$socket" ] || socket=$(general web_unix_socket)

if [ "$port" -eq 0 ] && [ -z "$socket" ]; then
    port=8081
elif [ "$port" -ne 0 ] && { [ "$port" -le 21 ] || [ "$port" -ge 65535 ]; }; then
    port=8081
fi

host=$(general web_host)
case $host in
    ''|0.0.0.0) host=localhost ;;
    *:*) host="[$host]" ;;
esac

root=$(general web_root | sed 's#^/*##; s#/*$##')
[ -z "$root" ] || root="/$root"

case $(general enable_https) in
    1) schemes="https http" ;;
    *) schemes="http https" ;;
esac

if [ -n "$socket" ]; then
    set -- --unix-socket "$socket"
    authority=localhost
else
    set --
    authority="$host:$port"
fi

key=$(general api_key)

probe() {
    if [ -n "$key" ]; then
        curl -fsSgk --max-time 2 "$@" -K - <<EOF | grep -q '"pid"'
url = "$scheme://$authority$root/api/v1/$key/?cmd=sb.ping"
EOF
    else
        curl -fsSgk -o /dev/null --max-time 2 "$@" "$scheme://$authority$root/favicon.ico"
    fi
}

for scheme in $schemes; do
    probe "$@" && exit 0
done
exit 1
