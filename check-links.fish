function check-links --description 'Mesh links from each radio in $radios, with peer IPs resolved'
    if not set -q radios
        echo "no radios set — run set-radios first" >&2
        return 1
    end
    if not command -q jq
        echo "jq required locally (pkg install jq / apt install jq)" >&2
        return 1
    end

    set -l tmp (mktemp -d)

    for ip in $radios
        ssh -o ConnectTimeout=5 root@$ip 'cat /sys/class/net/wlan0/address; cat /proc/net/arp; ifconfig br-wan; cat /etc/longtermlog/status.json' \
            > $tmp/$ip 2>/dev/null &
    end
    wait

    # global maps
    set -g _rmac; set -g _rip; set -g _amac; set -g _aip

    for ip in $radios
        set -l m (grep -m1 -oiE '^([0-9a-f]{2}:){5}[0-9a-f]{2}$' $tmp/$ip)
        test -n "$m"; and set -a _rmac (string lower $m); and set -a _rip $ip
        for l in (grep -iE '^[0-9.]+[[:space:]].*([0-9a-f]{2}:){5}[0-9a-f]{2}' $tmp/$ip)
            set -l g (string match -ri '^([0-9.]+)\s.*\s(([0-9a-f]{2}:){5}[0-9a-f]{2})' -- $l)
            test (count $g) -ge 3; and set -a _aip $g[2]; and set -a _amac (string lower $g[3])
        end
    end

    printf '%-16s %-17s %-16s %6s %5s %4s %7s %4s %8s %s\n' \
        FROM PEER_MAC PEER_IP RSSI PL% TQ HOP MCS INACT_ms ''

    for i in (seq (count $radios))
        set -l json (grep -m1 '^{' $tmp/$radios[$i])
        if test -z "$json"
            printf '%-16s %-17s %s\n' $radios[$i] '-' '** unreachable **'
            continue
        end

        for row in (echo $json | jq -r '
            .linkstate
            | (.mesh_stats | map({key: .orig_address, value: .}) | from_entries) as $m
            | .sta_stats[]
            | [ (.mac|ascii_downcase), .rssi, (.pl_ratio|floor),
                ($m[.mac].tq // "-"), ($m[.mac].hop_status // "-"),
                .mcs, .inactive ] | @tsv')

            set -l f (string split \t $row)
            set -l peerip -

            # 1. a radio in $radios
            set -l j (contains -i -- $f[1] $_rmac)
            if test -n "$j"
                set peerip $_rip[$j]
            else
                # 2. ARP on the radio MAC itself
                set j (contains -i -- $f[1] $_amac)
                if test -n "$j"
                    set peerip $_aip[$j]
                else
                    # 3. ARP on wlan0 MAC + 1 == br-wan MAC
                    set -l p (string split ':' $f[1])
                    set -l nxt (printf '%s:%s:%s:%s:%s:%02x' $p[1] $p[2] $p[3] $p[4] $p[5] (math "0x$p[6] + 1"))
                    set j (contains -i -- $nxt $_amac)
                    test -n "$j"; and set peerip "~$_aip[$j]"
                end
            end

            set -l flags
            test $f[2] -lt -70; and set -a flags weak-rssi
            test $f[3] -ge 30; and set -a flags high-loss
            string match -qr '^[0-9]+$' -- $f[4]; and test $f[4] -lt 150; and set -a flags low-tq
            test $f[7] -gt 1000; and set -a flags stale

            printf '%-16s %-17s %-16s %6s %5s %4s %7s %4s %8s %s\n' \
                $radios[$i] $f[1] $peerip $f[2] $f[3] $f[4] $f[5] $f[6] $f[7] (string join ',' $flags)
        end
    end

    set -e _rmac _rip _amac _aip
    rm -rf $tmp
end
