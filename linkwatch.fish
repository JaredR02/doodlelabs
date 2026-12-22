#!/usr/bin/env fish
#
# linkwatch.fish — watch Mesh Rider link state alongside the batman-adv route
#                  to a given neighbour, once per interval.
#
# Two modes:
#   remote (-r RADIO)  poll the radio over one persistent SSH connection.
#                      Nothing but ssh + awk needed locally. Use this from
#                      your workstation.
#   local  (default)   run against this machine's own jsonfilter/batctl.
#                      Only works ON a Mesh Rider radio.
#
# usage: ./linkwatch.fish -r 192.168.22.180 -m 2b:9f
#        ./linkwatch.fish -i 2 -f /tmp/linkstate_current.json

argparse 'r/radio=' 'u/user=' 'i/interval=' 'f/file=' 'm/mac=' 'h/help' -- $argv
or exit 1

if set -q _flag_help
    printf 'usage: linkwatch.fish [-r RADIO] [-u USER] [-i SECONDS] [-f FILE] [-m MAC]\n\n'
    printf '  -r, --radio     poll this radio over SSH (omit to run locally on a radio)\n'
    printf '  -u, --user      SSH user on the radio            (default root)\n'
    printf '  -i, --interval  seconds between samples          (default 1)\n'
    printf '  -f, --file      link state JSON on the radio     (default /tmp/linkstate_current.json)\n'
    printf '  -m, --mac       trailing octets of the neighbour (default 2b:9f)\n'
    exit 0
end

set -l interval 1
set -l statefile /tmp/linkstate_current.json
set -l suffix 2b:9f
set -l ssh_user root

set -q _flag_interval; and set interval $_flag_interval
set -q _flag_file; and set statefile $_flag_file
set -q _flag_mac; and set suffix $_flag_mac
set -q _flag_user; and set ssh_user $_flag_user

# Formats the record stream both modes produce: one line of jsonfilter values,
# then a batctl originator table, then a ---END--- terminator.
#   Brackets/parens are stripped, so after gsub the fields are
#   $1=*  $2=originator  $3=last-seen  $4=tq  $5=nexthop  $6=outgoing-if
#   substr($5,13) trims the nexthop MAC to its last two octets.
set -l formatter '
BEGIN { nline = 0; vals = ""; route = "" }
/^---END---$/ {
    printf "%-14s | %s\n", vals, (route != "" ? route : "no route");
    fflush();
    nline = 0; vals = ""; route = "";
    next
}
{
    nline++;
    if (nline == 1) { vals = $0; next }
    gsub(/[][()]/, "");
    if ($1 == "*" && tolower($2) ~ want "$" && route == "")
        route = ($2 == $5 ? "direct" : "via " substr($5, 13)) " tq " $4;
}'

function __linkwatch_bye --on-signal INT
    echo
    exit 0
end

printf 'noise peak act | route->%s\n' $suffix

if set -q _flag_radio
    # ---- remote: one SSH, remote loop, parse locally --------------------
    # The remote snippet deliberately contains no single quotes, so it
    # survives being built here and handed to sh on the radio.
    set -l remote 'while :; do
jsonfilter -i '$statefile' -e @.noise -e @.noise_peak -e @.activity 2>/dev/null | tr "\n" " "
echo
batctl o 2>/dev/null
echo ---END---
sleep '$interval'
done'

    printf '%s\n' $remote \
        | ssh -o ConnectTimeout=5 -o BatchMode=yes -o ServerAliveInterval=15 \
              $ssh_user@$_flag_radio sh -s \
        | awk -v want=$suffix $formatter

    set -l rc $status
    if test $rc -ne 0
        echo "linkwatch: SSH to $ssh_user@$_flag_radio ended (status $rc)" >&2
        echo "linkwatch: key-based login is required — BatchMode will not prompt for a password" >&2
    end
    exit $rc
end

# ---- local: must be running on a radio ----------------------------------
for cmd in jsonfilter batctl awk tr
    if not command -q $cmd
        echo "linkwatch: $cmd not found on this machine." >&2
        if test $cmd = jsonfilter -o $cmd = batctl
            echo "linkwatch: $cmd is part of Mesh Rider OS (OpenWrt) and only exists on the radio." >&2
            echo "linkwatch: to watch from here instead, run: linkwatch.fish -r <radio-ip>" >&2
        end
        exit 1
    end
end

if not test -r $statefile
    echo "linkwatch: cannot read $statefile (is the Link Status Log service running?)" >&2
    exit 1
end

function __linkwatch_produce --argument-names statefile interval
    while true
        jsonfilter -i $statefile -e '@.noise' -e '@.noise_peak' -e '@.activity' 2>/dev/null \
            | tr '\n' ' '
        echo
        batctl o 2>/dev/null
        echo ---END---
        sleep $interval
    end
end

__linkwatch_produce $statefile $interval | awk -v want=$suffix $formatter
