function loadfuncs --description 'Source function-definition .fish files in the current directory'
    argparse a/all n/dry-run -- $argv; or return
    
    set -l files *.fish
    if not set -q files[1]
        echo "loadfuncs: no .fish files in "(pwd) >&2
        return 1
    end
    
    set -l load
    set -l skip
    for f in $files
        if set -q _flag_all
            set -a load $f
        else if test -x $f
            set -a skip "$f (executable)"
        else if string match -qr '^#!' -- (read -l first <$f; echo $first)
            set -a skip "$f (shebang)"
        else if not __loadfuncs_pure $f
            set -a skip "$f (top-level code)"
        else
            set -a load $f
        end
    end
    
    if set -q _flag_dry_run
        for f in $load
            echo "would load  $f"
        end
        for s in $skip
            echo "would skip  $s"
        end
        return 0
    end
    
    set -l before (functions -n)
    for f in $load
        source $f
    end
    set -l added
    for fn in (functions -n)
        contains -- $fn $before; or set -a added $fn
    end
    echo "loaded "(count $added)" function(s): $added"
    if set -q skip[1]
        echo "skipped "(count $skip)": $skip"
    end
end
