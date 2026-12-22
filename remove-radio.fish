function remove-radio --description 'Drop one or more IPs from the saved radio list'
    if test (count $argv) -eq 0
        echo "usage: remove-radio <ip> [ip ...]"
        echo "current: $radios"
        return 1
    end
    if not set -q radios
        echo "no radios set — nothing to remove" >&2
        return 1
    end

    for ip in $argv
        contains -- $ip $radios; or echo "not in list: $ip" >&2
    end

    set -l keep
    for ip in $radios
        if contains -- $ip $argv
            echo "removed: $ip"
        else
            set -a keep $ip
        end
    end

    if test (count $keep) -eq 0
        set -e radios
        echo "radio list now empty"
    else
        set -U radios $keep
        echo "radios: $radios"
    end
end
