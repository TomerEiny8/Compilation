%{
/* 046266 Compilation Methods - Project part 2                              */
/* part2.lex - Lexical analyzer for C--.                                    */
/* Every recognized token is turned into a parse-tree leaf (yylval) and its */
/* token code is returned to the Bison parser (part2.y).                    */

#include <stdio.h>
#include <stdlib.h>
#include "part2_helpers.h"
#include "part2.tab.h"

/* Leaf for a token without a value: the node type is the lexeme itself    */
/* (keywords and one-character symbols), e.g. (<int>) or (<(>).             */
#define LEAF_NO_VALUE()      (yylval = makeNode(yytext, NULL, NULL))

/* Leaf for a token with a value: node type is the token name, value is    */
/* the lexeme, e.g. (<id,main>) or (<relop,<>).                             */
#define LEAF_VALUE(name)     (yylval = makeNode((name), yytext, NULL))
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

    /* ---------- reserved words (must precede {id}) ---------- */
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

    /* ---------- tokens carrying a value ---------- */
{realnum}   { LEAF_VALUE("realnum");    return REALNUM;    }
{integernum} { LEAF_VALUE("integernum"); return INTEGERNUM; }
{id}        { LEAF_VALUE("id");         return ID;         }
{str}       {
                /* value is the string without its surrounding quotes;  */
                /* yytext is left intact for a possible error message.  */
                char *inner = (char *)malloc(yyleng - 1);
                memcpy(inner, yytext + 1, yyleng - 2);
                inner[yyleng - 2] = '\0';
                yylval = makeNode("str", inner, NULL);
                free(inner);
                return STR;
            }

"=="|"<>"|"<="|">="|"<"|">" { LEAF_VALUE("relop");  return RELOP;  }
"+"|"-"     { LEAF_VALUE("addop");  return ADDOP;  }
"*"|"/"     { LEAF_VALUE("mulop");  return MULOP;  }
"="         { LEAF_VALUE("assign"); return ASSIGN; }
"&&"        { LEAF_VALUE("and");    return AND;    }
"||"        { LEAF_VALUE("or");     return OR;     }
"!"         { LEAF_VALUE("not");    return NOT;    }

    /* ---------- single-character symbols: token code is the char ---------- */
{symbol}    { LEAF_NO_VALUE(); return yytext[0]; }

    /* ---------- ignored input ---------- */
{whitespace} { /* skip */ }
"#"[^\r\n]* { /* comment: ignored */ }

    /* ---------- anything else is a lexical error ---------- */
.           {
                printf("Lexical error: '%s' in line number %d\n", yytext, yylineno);
                exit(1);
            }

%%
