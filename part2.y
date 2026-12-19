%{
/****************************************************************************/
/* 046266 Compilation Methods - Project part 2                              */
/* part2.y - Syntax analyzer (Bison) for C--                                */
/*                                                                          */
/* Parses the tokens returned by part2.lex according to the given grammar   */
/* and builds the parse tree bottom-up: each rule creates a node for its    */
/* syntax variable whose children are the nodes of its right-hand side.    */
/* On success parseTree points to the PROGRAM node and main()               */
/* (part2_helpers.c) prints the tree.                                       */
/****************************************************************************/

#include <stdio.h>
#include <stdlib.h>
#include <stdarg.h>
#include "part2_helpers.h"

extern int   yylex(void);
extern char *yytext;     /* current lexeme - printed in the error message */
extern int   yylineno;   /* current line   - printed in the error message */

void yyerror(const char *msg);

/* Root of the parse tree, used by dumpParseTree() in part2_helpers.c. */
ParserNode *parseTree = NULL;

static ParserNode *makeRuleNode(const char *type, int n, ...);
static ParserNode *makeEpsilonNode(const char *type);
%}

/* The semantic value of every grammar symbol is a parse tree node.       */
/* Placed in %code requires so it is also written to part2.tab.h, which   */
/* the lexer includes.                                                     */
%code requires {
#include "part2_helpers.h"
#define YYSTYPE ParserNode*
}

/****************************************************************************/
/*                                 Tokens                                   */
/* Keywords get a _KW suffix since names like "int" or "if" would clash     */
/* with C. The symbols ( ) [ ] { } , ; : are used as character literals.    */
/****************************************************************************/
%token INT_KW FLOAT_KW VOID_KW
%token WRITE_KW READ_KW WHILE_KW DO_KW IF_KW RETURN_KW
%token ID INTEGERNUM REALNUM STR
%token ASSIGN

/****************************************************************************/
/*            Precedence and associativity (lowest first, as in C)          */
/****************************************************************************/
%nonassoc THEN_KW    /* "if BEXP then STMT" takes this precedence (%prec)  */
%nonassoc ELSE_KW    /* higher than THEN_KW: shift else = closest if       */
%left  OR            /* ||                                                 */
%left  AND           /* &&                                                 */
%right NOT           /* !  (unary)                                         */
%left  RELOP         /* == <> < <= > >=                                    */
%left  ADDOP         /* + -                                                */
%left  MULOP         /* * /                                                */
%right CAST          /* not a real token: precedence of "( TYPE ) EXP"     */

%start PROGRAM

%%

/****************************************************************************/
/*                     Program, functions and declarations                  */
/****************************************************************************/

PROGRAM      : FDEFS                                   { parseTree = makeRuleNode("PROGRAM", 1, $1); }
             ;

FDEFS        : FDEFS FUNC_DEF_API BLK                  { $$ = makeRuleNode("FDEFS", 3, $1, $2, $3); }
             | FDEFS FUNC_DEC_API                      { $$ = makeRuleNode("FDEFS", 2, $1, $2); }
             | /* epsilon */                           { $$ = makeEpsilonNode("FDEFS"); }
             ;

FUNC_DEC_API : RETURN_TYPE ID '(' ')' ';'              { $$ = makeRuleNode("FUNC_DEC_API", 5, $1, $2, $3, $4, $5); }
             | RETURN_TYPE ID '(' FUNC_ARGLIST ')' ';' { $$ = makeRuleNode("FUNC_DEC_API", 6, $1, $2, $3, $4, $5, $6); }
             ;

FUNC_DEF_API : RETURN_TYPE ID '(' ')'                  { $$ = makeRuleNode("FUNC_DEF_API", 4, $1, $2, $3, $4); }
             | RETURN_TYPE ID '(' FUNC_ARGLIST ')'     { $$ = makeRuleNode("FUNC_DEF_API", 5, $1, $2, $3, $4, $5); }
             ;

RETURN_TYPE  : TYPE                                    { $$ = makeRuleNode("RETURN_TYPE", 1, $1); }
             | TYPE '[' INTEGERNUM ']'                 { $$ = makeRuleNode("RETURN_TYPE", 4, $1, $2, $3, $4); }
             ;

FUNC_ARGLIST : FUNC_ARGLIST ',' PARAM_DCL              { $$ = makeRuleNode("FUNC_ARGLIST", 3, $1, $2, $3); }
             | PARAM_DCL                               { $$ = makeRuleNode("FUNC_ARGLIST", 1, $1); }
             ;

BLK          : '{' STLIST '}'                          { $$ = makeRuleNode("BLK", 3, $1, $2, $3); }
             ;

PARAM_DCL    : ID ':' TYPE                             { $$ = makeRuleNode("PARAM_DCL", 3, $1, $2, $3); }
             | ID ':' TYPE '[' ']'                     { $$ = makeRuleNode("PARAM_DCL", 5, $1, $2, $3, $4, $5); }
             | ID ',' PARAM_DCL                        { $$ = makeRuleNode("PARAM_DCL", 3, $1, $2, $3); }
             ;

DCL          : ID ':' TYPE                             { $$ = makeRuleNode("DCL", 3, $1, $2, $3); }
             | ID ':' TYPE '[' INTEGERNUM ']'          { $$ = makeRuleNode("DCL", 6, $1, $2, $3, $4, $5, $6); }
             | ID ',' DCL                              { $$ = makeRuleNode("DCL", 3, $1, $2, $3); }
             ;

TYPE         : INT_KW                                  { $$ = makeRuleNode("TYPE", 1, $1); }
             | FLOAT_KW                                { $$ = makeRuleNode("TYPE", 1, $1); }
             | VOID_KW                                 { $$ = makeRuleNode("TYPE", 1, $1); }
             ;

/****************************************************************************/
/*                                Statements                                */
/****************************************************************************/

STLIST       : STLIST STMT                             { $$ = makeRuleNode("STLIST", 2, $1, $2); }
             | /* epsilon */                           { $$ = makeEpsilonNode("STLIST"); }
             ;

STMT         : DCL ';'                                 { $$ = makeRuleNode("STMT", 2, $1, $2); }
             | ASSN                                    { $$ = makeRuleNode("STMT", 1, $1); }
             | EXP ';'                                 { $$ = makeRuleNode("STMT", 2, $1, $2); }
             | CNTRL                                   { $$ = makeRuleNode("STMT", 1, $1); }
             | READ                                    { $$ = makeRuleNode("STMT", 1, $1); }
             | WRITE                                   { $$ = makeRuleNode("STMT", 1, $1); }
             | RETURN                                  { $$ = makeRuleNode("STMT", 1, $1); }
             | BLK                                     { $$ = makeRuleNode("STMT", 1, $1); }
             ;

RETURN       : RETURN_KW EXP ';'                       { $$ = makeRuleNode("RETURN", 3, $1, $2, $3); }
             | RETURN_KW ';'                           { $$ = makeRuleNode("RETURN", 2, $1, $2); }
             ;

WRITE        : WRITE_KW '(' EXP ')' ';'                { $$ = makeRuleNode("WRITE", 5, $1, $2, $3, $4, $5); }
             | WRITE_KW '(' STR ')' ';'                { $$ = makeRuleNode("WRITE", 5, $1, $2, $3, $4, $5); }
             ;

READ         : READ_KW '(' LVAL ')' ';'                { $$ = makeRuleNode("READ", 5, $1, $2, $3, $4, $5); }
             ;

ASSN         : LVAL ASSIGN EXP ';'                     { $$ = makeRuleNode("ASSN", 4, $1, $2, $3, $4); }
             ;

LVAL         : ID                                      { $$ = makeRuleNode("LVAL", 1, $1); }
             | ID '[' EXP ']'                          { $$ = makeRuleNode("LVAL", 4, $1, $2, $3, $4); }
             ;

             /* %prec THEN_KW: on "else" shift rather than reduce (dangling else) */
CNTRL        : IF_KW BEXP THEN_KW STMT ELSE_KW STMT    { $$ = makeRuleNode("CNTRL", 6, $1, $2, $3, $4, $5, $6); }
             | IF_KW BEXP THEN_KW STMT %prec THEN_KW   { $$ = makeRuleNode("CNTRL", 4, $1, $2, $3, $4); }
             | WHILE_KW BEXP DO_KW STMT                { $$ = makeRuleNode("CNTRL", 4, $1, $2, $3, $4); }
             ;

/****************************************************************************/
/*                               Expressions                                */
/****************************************************************************/

BEXP         : BEXP OR BEXP                            { $$ = makeRuleNode("BEXP", 3, $1, $2, $3); }
             | BEXP AND BEXP                           { $$ = makeRuleNode("BEXP", 3, $1, $2, $3); }
             | NOT BEXP                                { $$ = makeRuleNode("BEXP", 2, $1, $2); }
             | EXP RELOP EXP                           { $$ = makeRuleNode("BEXP", 3, $1, $2, $3); }
             | '(' BEXP ')'                            { $$ = makeRuleNode("BEXP", 3, $1, $2, $3); }
             ;

             /* %prec CAST: a cast binds tighter than * and +, e.g. (int)a*b = ((int)a)*b */
EXP          : EXP ADDOP EXP                           { $$ = makeRuleNode("EXP", 3, $1, $2, $3); }
             | EXP MULOP EXP                           { $$ = makeRuleNode("EXP", 3, $1, $2, $3); }
             | '(' EXP ')'                             { $$ = makeRuleNode("EXP", 3, $1, $2, $3); }
             | '(' TYPE ')' EXP %prec CAST             { $$ = makeRuleNode("EXP", 4, $1, $2, $3, $4); }
             | ID                                      { $$ = makeRuleNode("EXP", 1, $1); }
             | ID '[' EXP ']'                          { $$ = makeRuleNode("EXP", 4, $1, $2, $3, $4); }
             | NUM                                     { $$ = makeRuleNode("EXP", 1, $1); }
             | CALL                                    { $$ = makeRuleNode("EXP", 1, $1); }
             ;

NUM          : INTEGERNUM                              { $$ = makeRuleNode("NUM", 1, $1); }
             | REALNUM                                 { $$ = makeRuleNode("NUM", 1, $1); }
             ;

CALL         : ID '(' CALL_ARGS ')'                    { $$ = makeRuleNode("CALL", 4, $1, $2, $3, $4); }
             ;

CALL_ARGS    : /* epsilon */                           { $$ = makeEpsilonNode("CALL_ARGS"); }
             | CALL_ARGLIST                            { $$ = makeRuleNode("CALL_ARGS", 1, $1); }
             ;

CALL_ARGLIST : EXP                                     { $$ = makeRuleNode("CALL_ARGLIST", 1, $1); }
             | CALL_ARGLIST ',' EXP                    { $$ = makeRuleNode("CALL_ARGLIST", 3, $1, $2, $3); }
             ;

%%

/****************************************************************************/
/*                            Tree building helpers                         */
/****************************************************************************/

/* Creates the node of syntax variable 'type' for a rule with n symbols on  */
/* its right-hand side. The n arguments are the nodes of those symbols      */
/* ($1..$n); they are chained as siblings, left to right, and become the    */
/* children of the new node.                                                */
static ParserNode *makeRuleNode(const char *type, int n, ...)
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

/* Creates the node of syntax variable 'type' for an epsilon rule: its only */
/* child is an EPSILON node.                                                */
static ParserNode *makeEpsilonNode(const char *type)
{
    return makeNode(type, NULL, makeNode("EPSILON", NULL, NULL));
}

/****************************************************************************/
/*                               Error handling                             */
/****************************************************************************/

/* Called by the parser on a syntax error. Prints the lexeme of the current */
/* (lookahead) token and its line, then exits with code 2. Exiting here     */
/* rather than returning means yyparse never returns, so main() does not    */
/* print a tree and the exit code is 2, not 1.                              */
void yyerror(const char *msg)
{
    (void)msg;   /* Bison's own message is not used */
    printf("Syntax error: '%s' in line number %d\n", yytext, yylineno);
    exit(2);
}
