if [[ -o interactive ]]; then
    zmodload zsh/datetime
    typeset -gF _startup_begin=$EPOCHREALTIME _startup_last=$EPOCHREALTIME
    typeset -ga _startup_marks
    function _startup_mark {
        _startup_marks+=("$1" $(( EPOCHREALTIME - _startup_last )))
        _startup_last=$EPOCHREALTIME
    }
fi
