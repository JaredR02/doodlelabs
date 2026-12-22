#!/usr/bin/env fish

if not set -q radios
    echo "no radios set — run set-radios first" >&2
    exit 1
end

set -l stamp (date -u '+%Y%m%dT%H%M%SZ')
set -l dir (status dirname)/logs/$stamp
mkdir -p $dir

for ip in $radios
    ssh -o ConnectTimeout=5 root@$ip 'tar -czf - -C / etc/longtermlog' \
        > $dir/$ip.tar.gz 2> $dir/$ip.err &
end
wait

printf '\n%-18s %10s %8s %s\n' RADIO BYTES LINES STATUS

for ip in $radios
    if not test -s $dir/$ip.tar.gz
        printf '%-18s %10s %8s %s\n' $ip - - (string trim (head -1 $dir/$ip.err))
        continue
    end
    mkdir -p $dir/$ip
    tar -xzf $dir/$ip.tar.gz -C $dir/$ip
    set -l bytes (string trim (du -k $dir/$ip.tar.gz | cut -f1))"K"
    set -l lines (cat $dir/$ip/etc/longtermlog/*.log 2>/dev/null | wc -l | string trim)
    printf '%-18s %10s %8s %s\n' $ip $bytes $lines ok
end

echo
echo "logs in $dir"