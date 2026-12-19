%{
/****************************************************************************/
/* 046266 Compilation Methods - Project part 2                              */
/* part2.lex - Lexical analyzer (Flex) for C--                              */
/*                                                                          */
/* Token definitions are the ones from part 1. For every token a parse tree */
/* leaf is created and passed to the parser in yylval, and the token code   */
/* (defined by Bison in part2.tab.h) is returned.                           */
/****************************************************************************/

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "part2_helpers.h"
#include "part2.tab.h"

/* Leaf of a token without a value (keyword or symbol): the node type is   */
/* the lexeme itself, e.g. (<int>) or (<(>).                                */
#define LEAF_NO_VALUE()      (yylval = makeNode(yytext, NULL, NULL))

/* Leaf of a token with a value: the node type is the token name and the   */
/* value is the lexeme, e.g. (<id,main>) or (<relop,<>).                    */
#define LEAF_VALUE(name)     (yylval = makeNode((name), yytext, NULL))

static void makeStringLeaf(void);
%}

%option noyywrap
%option yylineno
%option nounput
%option noinput

whitespace  [ \t\r\n]
symbol      [\[\](){},;:]

id          [a-zA-Z][a-zA-Z0-9_]*
integernum  [0-9]+
realnum     [0-9]+\.[0-9]+
str         \"([^"\\\r\n]|\\[tn"])*\"

%%

    /* ---------- reserved words (listed before {id} so they win) ---------- */
int         { LEAF_NO_VALUE(); return INT_KW;    }
float       { LEAF_NO_VALUE(); return FLOAT_KW;  }
void        { LEAF_NO_VALUE(); return VOID_KW;   }
write       { LEAF_NO_VALUE(); return WRITE_KW;  }
read        { LEAF_NO_VALUE(); return READ_KW;   }
while       { LEAF_NO_VALUE(); return WHILE_KW;  }
do          { LEAF_NO_VALUE(); return DO_KW;     }
if          { LEAF_NO_VALUE(); return IF_KW;     }
then        { LEAF_NO_VALUE(); return THEN_KW;   }
else        { LEAF_NO_VALUE(); return ELSE_KW;   }
return      { LEAF_NO_VALUE(); return RETURN_KW; }

    /* ---------- tokens with a value ---------- */
{realnum}    { LEAF_VALUE("realnum");    return REALNUM;    }
{integernum} { LEAF_VALUE("integernum"); return INTEGERNUM; }
{id}         { LEAF_VALUE("id");         return ID;         }
{str}        { makeStringLeaf();         return STR;        }

"=="|"<>"|"<="|">="|"<"|">" { LEAF_VALUE("relop");  return RELOP;  }
"+"|"-"      { LEAF_VALUE("addop");  return ADDOP;  }
"*"|"/"      { LEAF_VALUE("mulop");  return MULOP;  }
"="          { LEAF_VALUE("assign"); return ASSIGN; }
"&&"         { LEAF_VALUE("and");    return AND;    }
"||"         { LEAF_VALUE("or");     return OR;     }
"!"          { LEAF_VALUE("not");    return NOT;    }

    /* ---------- one-character symbols: the token code is the character ---------- */
{symbol}     { LEAF_NO_VALUE(); return yytext[0]; }

    /* ---------- skipped input ---------- */
{whitespace} { /* ignored */ }
"#"[^\r\n]*  { /* comment until end of line - ignored */ }

    /* ---------- any other character is a lexical error ---------- */
.            {
                 printf("Lexical error: '%s' in line number %d\n", yytext, yylineno);
                 exit(1);
             }

%%

/* Creates the leaf of a str token. Its value is the string without the    */
/* surrounding quotes (escape sequences are kept as written). The inner    */
/* part is copied to a new buffer instead of changing yytext, because       */
/* yytext is printed as is if this token causes a syntax error.            */
static void makeStringLeaf(void)
{
    int innerLen = yyleng - 2;   /* lexeme length without the two quotes */
    char *inner = (char *)malloc(innerLen + 1);

    if (inner == NULL) {
        fprintf(stderr, "Failed malloc(string value)\n");
        exit(1);
    }
    memcpy(inner, yytext + 1, innerLen);
    inner[innerLen] = '\0';

    yylval = makeNode("str", inner, NULL);   /* makeNode keeps its own copy */
    free(inner);
}
