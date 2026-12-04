#!/bin/sh
set -eu
: "${UUID:?UUID environment variable is required}"
WS_PATH="${WS_PATH:-/tk-rail}"
sed -i "s|__UUID__|${UUID}|g; s|__WS_PATH__|${WS_PATH}|g" /etc/xray/config.json
exec /usr/local/bin/xray run -config /etc/xray/config.json
