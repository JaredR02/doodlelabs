function add-radio --description 'Append IPs to the saved radio list'
    if test (count $argv) -eq 0
        echo "usage: add-radio <ip> [ip ...]"
        return 1
    end
    for ip in $argv
        if contains -- $ip $radios
            echo "already present: $ip"
        else
            set -U radios $radios $ip
        end
    end
    echo "radios: $radios"
end
