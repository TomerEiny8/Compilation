#!/bin/bash
# run_tests2.sh - local tests for part2 (NOT part of the submission)
#
# Usage: bash run_tests2.sh [examples_dir]
#
# Sections:
#   1. build: must succeed and bison must report no conflicts
#   2. official examples, with LF and CRLF line endings: exact output and exit code
#   3. grammar coverage: every production of the grammar must appear in at least
#      one parse tree, and no tree may contain a production outside the grammar
#   4. precedence / associativity / dangling else
#   5. lexical details (token values, comments, line numbers)
#   6. error handling: exact message, exit code, and nothing else printed

ex=${1:-$(ls -d *2026_2027*/ 2>/dev/null | head -1)}
pass=0; fail=0
ok()  { echo "PASS  $1"; pass=$((pass+1)); }
bad() { echo "FAIL  $1"; fail=$((fail+1)); }

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# ============================== 1. build ==============================
make clean >/dev/null 2>&1
make > "$tmp/build.log" 2>&1; rc=$?
if [ $rc -ne 0 ]; then cat "$tmp/build.log"; echo "BUILD FAILED"; exit 1; fi
ok "build"
if grep -qi conflict "$tmp/build.log"; then bad "bison reported conflicts"; grep -i conflict "$tmp/build.log"
else ok "no bison conflicts"; fi

# all successful parse trees are collected here for the coverage check
: > "$tmp/all_trees"

# ========================= 2. official examples =========================
if [ -z "$ex" ] || [ ! -d "$ex" ]; then
    bad "examples folder not found (pass it as the first argument)"
else
    for cmm in "$ex"/*.cmm; do
        name=$(basename "$cmm" .cmm)
        case $name in *err*) want=2 ;; *) want=0 ;; esac
        sed 's/\r$//' "${cmm%.cmm}.tree" > "$tmp/exp"
        for form in lf crlf; do
            if [ $form = lf ]; then sed 's/\r$//' "$cmm" > "$tmp/in"
            else sed 's/\r$//; s/$/\r/' "$cmm" > "$tmp/in"; fi
            ./part2 < "$tmp/in" > "$tmp/out"; code=$?
            if cmp -s "$tmp/out" "$tmp/exp" && [ $code -eq $want ]; then ok "example $name ($form)"
            else bad "example $name ($form) exit=$code want=$want"; diff "$tmp/out" "$tmp/exp" | head; fi
        done
        [ $want -eq 0 ] && cat "$tmp/out" >> "$tmp/all_trees"
    done
fi

# ============================ helpers ============================
# run <input>: runs the parser on <input>; sets $code, output in $tmp/out
run() { printf '%s' "$1" > "$tmp/in"; ./part2 < "$tmp/in" > "$tmp/out"; code=$?; }

# good <desc> <input> [pattern ...]
#   must exit 0; each pattern must appear in the output with all whitespace removed
good() {
    local desc=$1 input=$2; shift 2
    run "$input"
    if [ $code -ne 0 ]; then bad "$desc (exit=$code, want 0)"; head -3 "$tmp/out"; return; fi
    cat "$tmp/out" >> "$tmp/all_trees"
    local flat; flat=$(tr -d ' \n' < "$tmp/out")
    for p in "$@"; do
        case $flat in *"$p"*) ;; *) bad "$desc (missing: $p)"; return ;; esac
    done
    ok "$desc"
}

# err <desc> <input> <exit code> <exact expected output line>
err() {
    run "$2"
    printf '%s\n' "$4" > "$tmp/exp"
    if [ $code -eq $3 ] && cmp -s "$tmp/out" "$tmp/exp"; then ok "$1"
    else bad "$1 (exit=$code want=$3)"; echo "      got:  $(head -c 300 "$tmp/out")"; echo "      want: $4"; fi
}

# ======================= 3. grammar coverage =======================
# One program that uses every production at least once.
read -r -d '' COVERAGE <<'EOF'
# grammar coverage program
void decl0();
int[5] decl1(a, b : int, c : float[]);
float f(x : float, y : int[]) {
    i, j : int;
    arr : float[10];
    e : void;
    read(i);
    read(arr[i + 1]);
    arr[0] = 1.5;
    j = (int)(float)i * 2 / 3 - 4 + (i);
    write(j);
    write("str with \"esc\"\t\n");
    f(1.0, arr);
    decl0();
    { k : int; k = decl1(i, j, arr[2]); }
    if i == j || !(i <> j) && i <= j then write(i); else { return; }
    if (i >= j) then return x;
    while i < j && j > 0 do i = i + 1;
    return x;
}
void empty() { }
EOF
good "coverage program parses" "$COVERAGE"

# Every production of the grammar, written as "LHS -> children" with node types.
cat > "$tmp/grammar" <<'EOF'
PROGRAM -> FDEFS
FDEFS -> FDEFS FUNC_DEF_API BLK
FDEFS -> FDEFS FUNC_DEC_API
FDEFS -> EPSILON
FUNC_DEC_API -> RETURN_TYPE id ( ) ;
FUNC_DEC_API -> RETURN_TYPE id ( FUNC_ARGLIST ) ;
FUNC_DEF_API -> RETURN_TYPE id ( )
FUNC_DEF_API -> RETURN_TYPE id ( FUNC_ARGLIST )
RETURN_TYPE -> TYPE
RETURN_TYPE -> TYPE [ integernum ]
FUNC_ARGLIST -> FUNC_ARGLIST , PARAM_DCL
FUNC_ARGLIST -> PARAM_DCL
BLK -> { STLIST }
PARAM_DCL -> id : TYPE
PARAM_DCL -> id : TYPE [ ]
PARAM_DCL -> id , PARAM_DCL
DCL -> id : TYPE
DCL -> id : TYPE [ integernum ]
DCL -> id , DCL
TYPE -> int
TYPE -> float
TYPE -> void
STLIST -> STLIST STMT
STLIST -> EPSILON
STMT -> DCL ;
STMT -> ASSN
STMT -> EXP ;
STMT -> CNTRL
STMT -> READ
STMT -> WRITE
STMT -> RETURN
STMT -> BLK
RETURN -> return EXP ;
RETURN -> return ;
WRITE -> write ( EXP ) ;
WRITE -> write ( str ) ;
READ -> read ( LVAL ) ;
ASSN -> LVAL assign EXP ;
LVAL -> id
LVAL -> id [ EXP ]
CNTRL -> if BEXP then STMT else STMT
CNTRL -> if BEXP then STMT
CNTRL -> while BEXP do STMT
BEXP -> BEXP or BEXP
BEXP -> BEXP and BEXP
BEXP -> not BEXP
BEXP -> EXP relop EXP
BEXP -> ( BEXP )
EXP -> EXP addop EXP
EXP -> EXP mulop EXP
EXP -> ( EXP )
EXP -> ( TYPE ) EXP
EXP -> id
EXP -> id [ EXP ]
EXP -> NUM
EXP -> CALL
NUM -> integernum
NUM -> realnum
CALL -> id ( CALL_ARGS )
CALL_ARGS -> EPSILON
CALL_ARGS -> CALL_ARGLIST
CALL_ARGLIST -> EXP
CALL_ARGLIST -> CALL_ARGLIST , EXP
EOF

# Extract "TYPE -> child types" for every internal node of every tree.
# A node line looks like "<indent>(<type>" or "<indent>(<type,value>"; the
# indentation is 2 spaces per level, so a node's parent is the last node
# seen one level up. Lines that only close a node ("  )") are skipped.
awk '
    /^ *\(</ {
        match($0, /^ */); depth = RLENGTH / 2
        s = substr($0, RLENGTH + 3)               # text after "(<"
        if (substr(s, 1, 1) == ",") t = ","       # the "," token itself
        else { t = s; sub(/[,>].*/, "", t) }
        if (depth == 0) n = 0                     # a new tree starts
        id = ++n; typ[id] = t; kids[id] = ""; at[depth] = id
        if (depth > 0) { p = at[depth - 1]; kids[p] = kids[p] " " t }
        next
    }
    /^ *\)$/ {                                    # node closed: emit its production
        match($0, /^ */); id = at[RLENGTH / 2]
        print typ[id] " ->" kids[id]
    }
' "$tmp/all_trees" | sort -u > "$tmp/seen"
sort -u "$tmp/grammar" > "$tmp/grammar_sorted"

missing=$(comm -23 "$tmp/grammar_sorted" "$tmp/seen")
extra=$(comm -13 "$tmp/grammar_sorted" "$tmp/seen")
if [ -z "$missing" ]; then ok "all $(wc -l < "$tmp/grammar_sorted") productions covered"
else bad "productions never produced:"; echo "$missing" | sed 's/^/      /'; fi
if [ -z "$extra" ]; then ok "trees contain only grammar productions"
else bad "trees contain productions outside the grammar:"; echo "$extra" | sed 's/^/      /'; fi

# ================== 4. precedence / associativity ==================
good "mulop binds tighter than addop" 'void f(){ x = a + b * c; }' \
     "(<EXP>(<EXP>(<id,a>))(<addop,+>)(<EXP>(<EXP>(<id,b>))(<mulop,*>)(<EXP>(<id,c>))))"
good "addop is left associative" 'void f(){ x = a - b + c; }' \
     "(<EXP>(<EXP>(<EXP>(<id,a>))(<addop,->)(<EXP>(<id,b>)))(<addop,+>)(<EXP>(<id,c>)))"
good "mulop is left associative" 'void f(){ x = a / b * c; }' \
     "(<EXP>(<EXP>(<EXP>(<id,a>))(<mulop,/>)(<EXP>(<id,b>)))(<mulop,*>)(<EXP>(<id,c>)))"
good "parentheses override precedence" 'void f(){ x = (a + b) * c; }' \
     "(<EXP>(<EXP>(<(>)(<EXP>(<EXP>(<id,a>))(<addop,+>)(<EXP>(<id,b>)))(<)>))(<mulop,*>)"
good "cast binds tighter than mulop" 'void f(){ x = (int)a * b; }' \
     "(<EXP>(<EXP>(<(>)(<TYPE>(<int>))(<)>)(<EXP>(<id,a>)))(<mulop,*>)(<EXP>(<id,b>)))"
good "cast binds tighter than addop" 'void f(){ x = (float)a + 55; }' \
     "(<EXP>(<EXP>(<(>)(<TYPE>(<float>))(<)>)(<EXP>(<id,a>)))(<addop,+>)"
good "nested casts" 'void f(){ x = (int)(float)a; }' \
     "(<EXP>(<(>)(<TYPE>(<int>))(<)>)(<EXP>(<(>)(<TYPE>(<float>))(<)>)(<EXP>(<id,a>))))"
good "arithmetic binds tighter than relop" 'void f(){ if a + b < c * d then x = 1; }' \
     "(<BEXP>(<EXP>(<EXP>(<id,a>))(<addop,+>)(<EXP>(<id,b>)))(<relop,<>)(<EXP>(<EXP>(<id,c>))(<mulop,*>)"
good "and binds tighter than or (right)" 'void f(){ if a<b || c<d && e<f then x=1; }' \
     "(<BEXP>(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>)))(<or,||>)(<BEXP>(<BEXP>(<EXP>(<id,c>))"
good "and binds tighter than or (left)" 'void f(){ if a<b && c<d || e<f then x=1; }' \
     "(<BEXP>(<BEXP>(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>)))(<and,&&>)"
good "or is left associative" 'void f(){ if a<b || c<d || e<f then x=1; }' \
     "(<BEXP>(<BEXP>(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>)))(<or,||>)"
good "and is left associative" 'void f(){ if a<b && c<d && e<f then x=1; }' \
     "(<BEXP>(<BEXP>(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>)))(<and,&&>)"
good "not binds tighter than and" 'void f(){ while !a<b && c<d do x=1; }' \
     "(<BEXP>(<BEXP>(<not,!>)(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>))))(<and,&&>)"
good "not binds tighter than or" 'void f(){ while !a<b || c<d do x=1; }' \
     "(<BEXP>(<BEXP>(<not,!>)(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>))))(<or,||>)"
good "double not" 'void f(){ while !!a<b do x=1; }' \
     "(<BEXP>(<not,!>)(<BEXP>(<not,!>)(<BEXP>(<EXP>(<id,a>))"
good "( BEXP ) vs ( EXP )" 'void f(){ if (a) < (b) then x=1; if ((a) < b) then x=1; }' \
     "(<BEXP>(<EXP>(<(>)(<EXP>(<id,a>))(<)>))(<relop,<>)(<EXP>(<(>)(<EXP>(<id,b>))(<)>)))" \
     "(<BEXP>(<(>)(<BEXP>(<EXP>(<(>)(<EXP>(<id,a>))(<)>))(<relop,<>)(<EXP>(<id,b>)))(<)>))"
good "dangling else binds to inner if" 'void f(){ if a<b then if c<d then x=1; else x=2; }' \
     "(<CNTRL>(<if>)(<BEXP>(<EXP>(<id,a>))(<relop,<>)(<EXP>(<id,b>)))(<then>)(<STMT>(<CNTRL>(<if>)(<BEXP>(<EXP>(<id,c>))(<relop,<>)(<EXP>(<id,d>)))(<then>)(<STMT>(<ASSN>(<LVAL>(<id,x>))(<assign,=>)(<EXP>(<NUM>(<integernum,1>)))(<;>)))(<else>)"
good "else inside while body" 'void f(){ while a<b do if c<d then x=1; else x=2; }' "(<do>)(<STMT>(<CNTRL>(<if>)"

# ======================= 5. lexical details =======================
good "all relop values" 'void f(){ if a==b && a<>b && a<=b && a>=b && a<b && a>b then x=1; }' \
     "(<relop,==>)" "(<relop,<>>)" "(<relop,<=>)" "(<relop,>=>)" "(<relop,<>)" "(<relop,>>)"
good "token values" 'void f(){ x_1 = 007 - 3.25 / y; }' \
     "(<id,x_1>)" "(<integernum,007>)" "(<addop,->)" "(<realnum,3.25>)" "(<mulop,/>)"
good "string value without quotes, escapes kept" 'void f(){ write("a\tb \"q\" \n"); write(""); }' \
     '(<str,a\tb\"q\"\n>)' '(<str,>)'
good "empty program" "" "(<PROGRAM>(<FDEFS>(<EPSILON>)))"
good "comments only" $'# nothing\n# here\n' "(<PROGRAM>(<FDEFS>(<EPSILON>)))"
good "comment at end of line and file" $'void f() { # c1\n x = 1; # c2\n} # end' "(<id,f>)"
good "no whitespace at all" 'void f(){x=1;if a<b then x=2;else{return;}}' "(<else>)"
good "keyword prefix is an identifier" 'void f(){ iffy = intx + returns; }' "(<id,iffy>)" "(<id,intx>)" "(<id,returns>)"
good "declaration-only file" 'int f(a:int[]); void g();' "(<FUNC_DEC_API>"

# ======================= 6. error handling =======================
# lexical errors (exit 1)
err "lexical: illegal char"          $'void main() {\n a = 3 $ 4;\n}'  1 "Lexical error: '\$' in line number 2"
err "lexical: before any token"      '@'                                1 "Lexical error: '@' in line number 1"
err "lexical: unterminated string"   $'void f() {\n write("abc);\n}'   1 "Lexical error: '\"' in line number 2"
err "lexical: bad escape in string"  'void f() { write("a\q"); }'       1 "Lexical error: '\"' in line number 1"
err "lexical: real without fraction" 'void f() { x = 1.; }'             1 "Lexical error: '.' in line number 1"
err "lexical: single &"              'void f() { if a<b & c<d then x=1; }' 1 "Lexical error: '&' in line number 1"
err "lexical: id starting with _"    'void f() { _x = 1; }'             1 "Lexical error: '_' in line number 1"
err "lexical: line count after comments and CRLF" $'# c\r\n\r\nvoid f() {\r\n ?' 1 "Lexical error: '?' in line number 4"

# syntax errors (exit 2)
err "syntax: missing ;"              $'void f() {\n x = 1\n}'           2 "Syntax error: '}' in line number 3"
err "syntax: else without if"        'void f() { else x = 1; }'         2 "Syntax error: 'else' in line number 1"
err "syntax: type keyword as stmt"   'void f() { int x; }'              2 "Syntax error: 'int' in line number 1"
err "syntax: nested function def"    'void f() { void g() { } }'        2 "Syntax error: 'void' in line number 1"
err "syntax: statement at top level" 'x = 1;'                           2 "Syntax error: 'x' in line number 1"
err "syntax: decl without type"      'void f() { a, b; }'               2 "Syntax error: ';' in line number 1"
err "syntax: array param with size"  'void f(a : int[3]) { }'           2 "Syntax error: '3' in line number 1"
err "syntax: array decl without size" 'void f() { a : int[]; }'         2 "Syntax error: ']' in line number 1"
err "syntax: return type array no size" 'int[] f() { }'                 2 "Syntax error: ']' in line number 1"
err "syntax: func def with ;"        'void f(); { }'                    2 "Syntax error: '{' in line number 1"
err "syntax: trailing comma in call" 'void f() { g(a, ); }'             2 "Syntax error: ')' in line number 1"
err "syntax: bool exp as value"      'void f() { x = a < b; }'          2 "Syntax error: '<' in line number 1"
err "syntax: assign to call"         'void f() { g() = 1; }'            2 "Syntax error: '=' in line number 1"
err "syntax: if without then"        'void f() { if a < b x = 1; }'     2 "Syntax error: 'x' in line number 1"
err "syntax: missing condition"      'void f() { while do x = 1; }'     2 "Syntax error: 'do' in line number 1"
err "syntax: string as expression"   'void f() { x = "s"; }'            2 "Syntax error: '\"s\"' in line number 1"
err "syntax: write of string + exp"  'void f() { write("s" + 1); }'     2 "Syntax error: '+' in line number 1"
err "syntax: read of a number"       'void f() { read(5); }'            2 "Syntax error: '5' in line number 1"
err "syntax: unclosed block at EOF"  'void f() {'                       2 "Syntax error: '' in line number 1"
err "syntax: extra closing brace"    'void f() { } }'                   2 "Syntax error: '}' in line number 1"
err "syntax: line count with comments" $'# a\n# b\nvoid f() {\n\n  x = = 1;\n}' 2 "Syntax error: '=' in line number 5"
err "syntax error reported before a later lexical error" 'void f() { x y $ }' 2 "Syntax error: 'y' in line number 1"
err "lexical error reported before a later syntax error" 'void f() { $ x y }' 1 "Lexical error: '\$' in line number 1"

echo "----------------------------"
echo "passed: $pass   failed: $fail"
[ $fail -eq 0 ]
