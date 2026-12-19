# 046266 Compilation Methods - Project part 2
# Builds the syntax analyzer "part2" from the Bison parser (part2.y),
# the Flex lexer (part2.lex) and the given helper functions (part2_helpers.c).

CC    = gcc
LEX   = flex
BISON = bison

# Link the parser, the lexer and the helpers (main() is in part2_helpers.c)
part2: part2.tab.c lex.yy.c part2_helpers.c part2_helpers.h
	$(CC) -o part2 part2.tab.c lex.yy.c part2_helpers.c

# Parser; -d also writes part2.tab.h with the token codes for the lexer
part2.tab.c part2.tab.h: part2.y part2_helpers.h
	$(BISON) -d part2.y

# Lexer (includes part2.tab.h)
lex.yy.c: part2.lex part2.tab.h part2_helpers.h
	$(LEX) part2.lex

.PHONY: clean
clean:
	rm -f part2 part2.tab.c part2.tab.h part2.output lex.yy.c
