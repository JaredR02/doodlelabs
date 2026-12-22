#!/usr/bin/env fish

if not set -q radios
    echo "no radios set — run set-radios first" >&2
    exit 1
end

for r in $radios
    set now (date -u '+%Y-%m-%d %H:%M:%S')
    ssh root@$r "date -u -s '$now'; touch /etc/timestamp"
end
