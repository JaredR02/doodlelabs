function __loadfuncs_pure --description 'True if file contains only function definitions' --argument-names file
    set -l depth 0
    while read -l line
        for stmt in (string split ';' -- $line)
            set -l t (string trim -- $stmt)
            test -z "$t"; and continue
            string match -q '#*' -- $t; and continue
            set -l first (string split -n -m1 ' ' -- $t)[1]
            if test $depth -eq 0; and test "$first" != function
                return 1
            end
            switch $first
                case function if for while switch begin
                    set depth (math $depth + 1)
                case end
                    set depth (math $depth - 1)
            end
        end
    end <$file
    return 0
end
