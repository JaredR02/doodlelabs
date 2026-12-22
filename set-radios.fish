function set-radios --description 'Save the radio IP list for other doodlelabs scripts'
    if test (count $argv) -eq 0
        echo "usage: set-radios <ip> [ip ...]"
        echo "current: $radios"
        return 1
    end
    set -U radios $argv
    echo "saved "(count $radios)" radio(s): $radios"
end
