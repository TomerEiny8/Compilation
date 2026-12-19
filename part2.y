%{
/* 046266 Compilation Methods - Project part 2                              */
/* part2.y - Syntax analyzer for C--.                                       */
/* Parses the token stream produced by part2.lex according to the given    */
/* grammar and builds the parse tree. On success parseTree points to the   */
/* PROGRAM root node, which main() (part2_helpers.c) then prints.          */

#include <stdio.h>
#include <stdlib.h>
#include <stdarg.h>
#include "part2_helpers.h"

extern int   yylex(void);
extern char *yytext;     /* current lexeme, used in error messages */
extern int   yylineno;   /* current line, used in error messages   */

void yyerror(const char *msg);

/* Root of the parse tree; read by dumpParseTree() in part2_helpers.c. */
ParserNode *parseTree = NULL;

/* Builds a node for syntax variable 'type' whose children are the n      */
/* given nodes, in order (left to right = right-hand side of the rule).   */
static ParserNode *mk(const char *type, int n, ...);

/* Builds a node for syntax variable 'type' derived by an epsilon rule.   */
static ParserNode *mkEps(const char *type);
%}

/* The semantic value of every grammar symbol is a parse-tree node. */
%code requires {
#include "part2_helpers.h"
#define YYSTYPE ParserNode*
}

/* ---------- tokens (single-character symbols are used as char literals) ---------- */
%token INT_KW FLOAT_KW VOID_KW
%token WRITE_KW READ_KW WHILE_KW DO_KW IF_KW RETURN_KW
%token ID INTEGERNUM REALNUM STR
%token ASSIGN

/* ---------- precedence & associativity, lowest first (as in C/C++) ---------- */
%nonassoc THEN_KW            /* dangling else: "if..then STMT" is reduced only */
%nonassoc ELSE_KW            /* when no 'else' follows - else binds to nearest */
%left  OR
%left  AND
%right NOT
%left  RELOP
%left  ADDOP
%left  MULOP
%right CAST                  /* pseudo token: precedence of ( TYPE ) EXP */

%start PROGRAM

%%

PROGRAM      : FDEFS                                   { parseTree = mk("PROGRAM", 1, $1); }
             ;

FDEFS        : FDEFS FUNC_DEF_API BLK                  { $$ = mk("FDEFS", 3, $1, $2, $3); }
             | FDEFS FUNC_DEC_API                      { $$ = mk("FDEFS", 2, $1, $2); }
             | /* epsilon */                           { $$ = mkEps("FDEFS"); }
             ;

FUNC_DEC_API : RETURN_TYPE ID '(' ')' ';'              { $$ = mk("FUNC_DEC_API", 5, $1, $2, $3, $4, $5); }
             | RETURN_TYPE ID '(' FUNC_ARGLIST ')' ';' { $$ = mk("FUNC_DEC_API", 6, $1, $2, $3, $4, $5, $6); }
             ;

FUNC_DEF_API : RETURN_TYPE ID '(' ')'                  { $$ = mk("FUNC_DEF_API", 4, $1, $2, $3, $4); }
             | RETURN_TYPE ID '(' FUNC_ARGLIST ')'     { $$ = mk("FUNC_DEF_API", 5, $1, $2, $3, $4, $5); }
             ;

RETURN_TYPE  : TYPE                                    { $$ = mk("RETURN_TYPE", 1, $1); }
             | TYPE '[' INTEGERNUM ']'                 { $$ = mk("RETURN_TYPE", 4, $1, $2, $3, $4); }
             ;

FUNC_ARGLIST : FUNC_ARGLIST ',' PARAM_DCL              { $$ = mk("FUNC_ARGLIST", 3, $1, $2, $3); }
             | PARAM_DCL                               { $$ = mk("FUNC_ARGLIST", 1, $1); }
             ;

BLK          : '{' STLIST '}'                          { $$ = mk("BLK", 3, $1, $2, $3); }
             ;

PARAM_DCL    : ID ':' TYPE                             { $$ = mk("PARAM_DCL", 3, $1, $2, $3); }
             | ID ':' TYPE '[' ']'                     { $$ = mk("PARAM_DCL", 5, $1, $2, $3, $4, $5); }
             | ID ',' PARAM_DCL                        { $$ = mk("PARAM_DCL", 3, $1, $2, $3); }
             ;

DCL          : ID ':' TYPE                             { $$ = mk("DCL", 3, $1, $2, $3); }
             | ID ':' TYPE '[' INTEGERNUM ']'          { $$ = mk("DCL", 6, $1, $2, $3, $4, $5, $6); }
             | ID ',' DCL                              { $$ = mk("DCL", 3, $1, $2, $3); }
             ;

TYPE         : INT_KW                                  { $$ = mk("TYPE", 1, $1); }
             | FLOAT_KW                                { $$ = mk("TYPE", 1, $1); }
             | VOID_KW                                 { $$ = mk("TYPE", 1, $1); }
             ;

STLIST       : STLIST STMT                             { $$ = mk("STLIST", 2, $1, $2); }
             | /* epsilon */                           { $$ = mkEps("STLIST"); }
             ;

STMT         : DCL ';'                                 { $$ = mk("STMT", 2, $1, $2); }
             | ASSN                                    { $$ = mk("STMT", 1, $1); }
             | EXP ';'                                 { $$ = mk("STMT", 2, $1, $2); }
             | CNTRL                                   { $$ = mk("STMT", 1, $1); }
             | READ                                    { $$ = mk("STMT", 1, $1); }
             | WRITE                                   { $$ = mk("STMT", 1, $1); }
             | RETURN                                  { $$ = mk("STMT", 1, $1); }
             | BLK                                     { $$ = mk("STMT", 1, $1); }
             ;

RETURN       : RETURN_KW EXP ';'                       { $$ = mk("RETURN", 3, $1, $2, $3); }
             | RETURN_KW ';'                           { $$ = mk("RETURN", 2, $1, $2); }
             ;

WRITE        : WRITE_KW '(' EXP ')' ';'                { $$ = mk("WRITE", 5, $1, $2, $3, $4, $5); }
             | WRITE_KW '(' STR ')' ';'                { $$ = mk("WRITE", 5, $1, $2, $3, $4, $5); }
             ;

READ         : READ_KW '(' LVAL ')' ';'                { $$ = mk("READ", 5, $1, $2, $3, $4, $5); }
             ;

ASSN         : LVAL ASSIGN EXP ';'                     { $$ = mk("ASSN", 4, $1, $2, $3, $4); }
             ;

LVAL         : ID                                      { $$ = mk("LVAL", 1, $1); }
             | ID '[' EXP ']'                          { $$ = mk("LVAL", 4, $1, $2, $3, $4); }
             ;

CNTRL        : IF_KW BEXP THEN_KW STMT ELSE_KW STMT    { $$ = mk("CNTRL", 6, $1, $2, $3, $4, $5, $6); }
             | IF_KW BEXP THEN_KW STMT %prec THEN_KW   { $$ = mk("CNTRL", 4, $1, $2, $3, $4); }
             | WHILE_KW BEXP DO_KW STMT                { $$ = mk("CNTRL", 4, $1, $2, $3, $4); }
             ;

BEXP         : BEXP OR BEXP                            { $$ = mk("BEXP", 3, $1, $2, $3); }
             | BEXP AND BEXP                           { $$ = mk("BEXP", 3, $1, $2, $3); }
             | NOT BEXP                                { $$ = mk("BEXP", 2, $1, $2); }
             | EXP RELOP EXP                           { $$ = mk("BEXP", 3, $1, $2, $3); }
             | '(' BEXP ')'                            { $$ = mk("BEXP", 3, $1, $2, $3); }
             ;

EXP          : EXP ADDOP EXP                           { $$ = mk("EXP", 3, $1, $2, $3); }
             | EXP MULOP EXP                           { $$ = mk("EXP", 3, $1, $2, $3); }
             | '(' EXP ')'                             { $$ = mk("EXP", 3, $1, $2, $3); }
             | '(' TYPE ')' EXP %prec CAST             { $$ = mk("EXP", 4, $1, $2, $3, $4); }
             | ID                                      { $$ = mk("EXP", 1, $1); }
             | ID '[' EXP ']'                          { $$ = mk("EXP", 4, $1, $2, $3, $4); }
             | NUM                                     { $$ = mk("EXP", 1, $1); }
             | CALL                                    { $$ = mk("EXP", 1, $1); }
             ;

NUM          : INTEGERNUM                              { $$ = mk("NUM", 1, $1); }
             | REALNUM                                 { $$ = mk("NUM", 1, $1); }
             ;

CALL         : ID '(' CALL_ARGS ')'                    { $$ = mk("CALL", 4, $1, $2, $3, $4); }
             ;

CALL_ARGS    : /* epsilon */                           { $$ = mkEps("CALL_ARGS"); }
             | CALL_ARGLIST                            { $$ = mk("CALL_ARGS", 1, $1); }
             ;

CALL_ARGLIST : EXP                                     { $$ = mk("CALL_ARGLIST", 1, $1); }
             | CALL_ARGLIST ',' EXP                    { $$ = mk("CALL_ARGLIST", 3, $1, $2, $3); }
             ;

%%

static ParserNode *mk(const char *type, int n, ...)
{
    ParserNode *children = NULL;
    va_list args;
    int i;

    va_start(args, n);
    for (i = 0; i < n; i++)
        children = concatList(children, va_arg(args, ParserNode *));
    va_end(args);

    return makeNode(type, NULL, children);
}

static ParserNode *mkEps(const char *type)
{
    return makeNode(type, NULL, makeNode("EPSILON", NULL, NULL));
}

/* Called by the parser on a syntax error: report the offending lexeme and */
/* stop immediately with exit code 2 (no parse tree is printed).           */
void yyerror(const char *msg)
{
    (void)msg;
    printf("Syntax error: '%s' in line number %d\n", yytext, yylineno);
    exit(2);
}
