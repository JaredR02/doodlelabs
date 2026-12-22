function mesh-stations --description 'Print the IP and MAC of every station on a Mesh Rider subnet'
    argparse 's/subnet=' 'i/interface=' 'r/radio=' 'u/user=' 'N/no-sweep' 'h/help' -- $argv
    or return 1

    if set -q _flag_help
        printf 'usage: mesh-stations [-s SUBNET] [-i IFACE] [-r RADIO] [-u USER] [-N]\n\n'
        printf '  -s, --subnet     CIDR to sweep            (default 192.168.22.0/24)\n'
        printf '  -i, --interface  interface for arp-scan   (default: let it choose)\n'
        printf '  -r, --radio      radio to query over SSH for mesh topology\n'
        printf '  -u, --user       SSH user on the radio    (default root)\n'
        printf '  -N, --no-sweep   skip active discovery, read the ARP cache as-is\n\n'
        printf 'Without -r you get IP/MAC. With -r you also get which radio each\n'
        printf 'station sits behind, from the batman-adv translation table.\n'
        return 0
    end

    set -l subnet 192.168.22.0/24
    set -q _flag_subnet; and set subnet $_flag_subnet

    set -l ssh_user root
    set -q _flag_user; and set ssh_user $_flag_user

    # ---- 1. make sure the ARP cache actually knows about the subnet -------
    if not set -q _flag_no_sweep
        __mesh_stations_sweep $subnet $_flag_interface
    end

    # ---- 2. optional: mesh topology, straight off a radio ----------------
    #        dc = distributed ARP table (IP<->MAC, if compiled in)
    #        tg = global translation table (every client MAC, and its radio)
    set -l mesh
    if set -q _flag_radio
        set mesh (ssh -o ConnectTimeout=5 -o BatchMode=yes $ssh_user@$_flag_radio \
            'batctl dc 2>/dev/null; batctl tg 2>/dev/null' 2>/dev/null)
        if test -z "$mesh"
            echo "mesh-stations: no mesh tables from $_flag_radio (SSH failed, or batctl unavailable)" >&2
        end
    end

    # ---- 3. the host's own neighbour table -------------------------------
    set -l neigh
    if command -q ip
        set neigh (ip -4 neigh show 2>/dev/null)
    else
        set neigh (arp -an 2>/dev/null)
    end

    if test -z "$neigh"
        echo "mesh-stations: neighbour table is empty — wrong interface, or nothing answered" >&2
        return 1
    end

    # ---- 4. join on MAC and print ----------------------------------------
    printf '%-15s  %-17s  %-6s  %s\n' IP MAC VENDOR BEHIND
    begin
        printf '%s\n' $mesh
        echo '===ARP==='
        printf '%s\n' $neigh
    end | awk '
    # Interval expressions {n} are unsupported by some awks, so patterns are
    # spelled out longhand. Tokens are split off and matched whole rather than
    # searched for inline, because not every awk does leftmost-longest on
    # trailing optional groups -- that bug silently turns .180 into .18.
    BEGIN {
        H     = "[0-9a-fA-F][0-9a-fA-F]?";
        MACRE = "^" H ":" H ":" H ":" H ":" H ":" H "$";
        D     = "[0-9][0-9]?[0-9]?";
        IPRE  = "^" D "[.]" D "[.]" D "[.]" D "$";
        SEP   = "[] \t()[]+";
    }
    function norm(m,   a, i, n, s) {
        m = tolower(m); n = split(m, a, ":"); s = "";
        for (i = 1; i <= n; i++)
            s = s (i > 1 ? ":" : "") (length(a[i]) < 2 ? "0" a[i] : a[i]);
        return s;
    }
    # Fills M[1..n] with the MACs on the line in order and returns n;
    # sets IP to the first IPv4 address on the line, or "".
    function scan(line,   i, n, f, nm) {
        n = split(line, f, SEP); nm = 0; IP = "";
        for (i = 1; i <= n; i++) {
            if (f[i] ~ MACRE) M[++nm] = norm(f[i]);
            else if (IP == "" && f[i] ~ IPRE) IP = f[i];
        }
        return nm;
    }
    /^===ARP===$/ { arp = 1; next }
    {
        nm = scan($0);
        if (nm < 1) next;
        mac = M[1];
        seen[mac] = 1;
        if (IP != "") ipof[mac] = IP;
        if (!arp && nm >= 2 && M[2] != mac) via[mac] = M[2];
    }
    END {
        for (m in seen) {
            v = (substr(m, 1, 8) == "00:30:1a") ? "doodle" : "-";
            printf "%-15s  %-17s  %-6s  %s\n", (ipof[m] != "" ? ipof[m] : "?"),
                   m, v, (m in via ? "via " via[m] : "direct");
        }
    }' | sort -V
end

function __mesh_stations_sweep --argument-names subnet iface
    if command -q arp-scan
        set -l args --retry=2 --quiet
        test -n "$iface"; and set -a args --interface=$iface
        if sudo -n true 2>/dev/null
            sudo arp-scan $args $subnet >/dev/null 2>&1
            return
        end
    end

    if command -q fping
        fping -a -q -g $subnet >/dev/null 2>&1
        return
    end

    if command -q nmap
        nmap -sn -n $subnet >/dev/null 2>&1
        return
    end

    # No tooling: sweep the /24 by hand. Flags differ across platforms.
    set -l popts -c 1 -W 1
    test (uname) = Darwin; and set popts -c 1 -t 1

    set -l base (string replace -r '/.*' '' -- $subnet)
    set -l o (string split '.' -- $base)
    for n in (seq 1 254)
        ping $popts $o[1].$o[2].$o[3].$n >/dev/null 2>&1 &
    end
    wait
end
