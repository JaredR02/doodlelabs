function _radio_probe --argument-names ip out
    set -l ping DOWN; set -l rtt -
    # ping -W is milliseconds on macOS, seconds on Linux: wait 1 s on both
    set -l wait 1
    test (uname) = Darwin; and set wait 1000
    set -l m (ping -c1 -W$wait $ip 2>/dev/null | string match -r 'time=([0-9.]+)')
    if test (count $m) -ge 2
        set ping up; set rtt $m[2]
    end

    set -l ssh FAIL; set -l host -; set -l upt -; set -l mac -; set -l peers

    set -l o (ssh -o BatchMode=yes -o ConnectTimeout=5 root@$ip '
        uname -n
        cut -d. -f1 /proc/uptime
        cat /sys/class/net/wlan0/address
        iw dev wlan0 station dump | grep Station' 2>/dev/null)

    if test (count $o) -ge 3
        set ssh ok
        set host $o[1]
        set upt $o[2]
        set mac (string lower (string trim $o[3]))
        if test (count $o) -gt 3
            for l in $o[4..-1]
                set -l g (string match -ri '([0-9a-f]{2}(:[0-9a-f]{2}){5})' -- $l)
                test (count $g) -ge 2; and set -a peers (string lower $g[2])
            end
        end
    end

    printf '%-16s %5s %8s %5s %-18s %5d %9s %s\n' \
        $ip $ping $rtt $ssh $mac (count $peers) $upt $host > $out
    printf '%s\n' $mac > $out.mac
    printf '%s\n' $peers > $out.peers
end

function check-radios --description 'Ping/SSH check every IP in $radios, with MACs'
    if not set -q radios
        echo "no radios set — run set-radios first" >&2
        return 1
    end

    set -l tmp (mktemp -d)
    set -l n 0
    for ip in $radios
        set n (math $n + 1)
        _radio_probe $ip $tmp/$n &
    end
    wait

    printf '%-16s %5s %8s %5s %-18s %5s %9s %s\n' \
        RADIO PING RTT_ms SSH OWN_MAC PEERS UPTIME_s HOSTNAME
    for i in (seq (count $radios))
        cat $tmp/$i
    end

    # MAC -> IP map, built from the radios themselves
    set -l kmac; set -l kip
    for i in (seq (count $radios))
        set -l m (string trim (cat $tmp/$i.mac 2>/dev/null))
        if test -n "$m"; and test "$m" != -
            set -a kmac $m; set -a kip $radios[$i]
        end
    end

    echo
    echo "peers seen:"
    for i in (seq (count $radios))
        set -l p (cat $tmp/$i.peers 2>/dev/null | string match -r '.+')
        test (count $p) -eq 0; and continue
        set -l labels
        for mac in $p
            set -l j (contains -i -- $mac $kmac)
            if test -n "$j"
                set -a labels "$kip[$j]"
            else
                set -a labels $mac
            end
        end
        printf '  %-16s %s\n' $radios[$i] (string join '  ' $labels)
    end

    rm -rf $tmp
end
