#!/usr/bin/env fish

if not set -q radios
    echo "no radios set — run set-radios first" >&2
    exit 1
end

set -l interval 30
if set -q argv[1]
    if string match -qr '^[0-9]+$' -- $argv[1]
        set interval $argv[1]
    else
        echo "usage: mesh-report [seconds]" >&2
        exit 1
    end
end

set -l txstat /sys/class/net/wlan0/statistics/tx_bytes
set -l probe "cat $txstat; iw dev wlan0 survey dump | grep -A6 'in use'"

function _ms --argument-names label text
    set -l m (string match -r "channel $label time:\s+([0-9]+)" -- $text)
    if test (count $m) -ge 2
        echo $m[2]
    else
        echo 0
    end
end

function _bytes --argument-names text
    set -l m (string match -r '^([0-9]+)' -- $text)
    if test (count $m) -ge 2
        echo $m[2]
    else
        echo 0
    end
end

mkdir -p (status dirname)/logs
set -l log (status dirname)/logs/mesh-(date -u '+%Y%m%dT%H%M%SZ')-$interval"s".log

set -l s1
for ip in $radios
    set -a s1 (string join ' ' (ssh root@$ip $probe))
end

sleep $interval

set -l s2
for ip in $radios
    set -a s2 (string join ' ' (ssh root@$ip $probe))
end

begin
    printf '# mesh report %s UTC (%ss window)\n\n' (date -u '+%Y-%m-%d %H:%M:%S') $interval
    printf '%-18s %8s %8s %8s %8s\n' RADIO Mbps busy% rx% tx%

    set -l total 0
    for i in (seq (count $radios))
        set -l mbps (math "(" (_bytes $s2[$i]) "-" (_bytes $s1[$i]) ") * 8 / ($interval * 1000000)")
        set total (math "$total + $mbps")

        set -l da (math (_ms active $s2[$i]) - (_ms active $s1[$i]))

        if test $da -le 0
            printf '%-18s %8.2f %8s %8s %8s\n' $radios[$i] $mbps n/a n/a n/a
            continue
        end

        set -l db (math (_ms busy $s2[$i]) - (_ms busy $s1[$i]))
        set -l dr (math (_ms receive $s2[$i]) - (_ms receive $s1[$i]))
        set -l dt (math (_ms transmit $s2[$i]) - (_ms transmit $s1[$i]))

        printf '%-18s %8.2f %8.1f %8.1f %8.1f\n' $radios[$i] $mbps \
            (math "$db * 100 / $da") (math "$dr * 100 / $da") (math "$dt * 100 / $da")
    end

    printf '%-18s %8.2f %8s %8s %8s   <- TOTAL\n' MESH $total '' '' ''
end | tee $log

echo >> $log
echo "## raw survey dumps (end of window)" >> $log
for i in (seq (count $radios))
    echo "=== $radios[$i]" >> $log
    echo $s2[$i] >> $log
end

echo
echo "saved to $log (raw dumps appended)"
