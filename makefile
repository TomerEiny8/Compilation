CC    = gcc
LEX   = flex
BISON = bison

part2: part2.tab.c lex.yy.c part2_helpers.c part2_helpers.h
	$(CC) -o part2 part2.tab.c lex.yy.c part2_helpers.c

part2.tab.c part2.tab.h: part2.y part2_helpers.h
	$(BISON) -d part2.y

lex.yy.c: part2.lex part2.tab.h part2_helpers.h
	$(LEX) part2.lex

.PHONY: clean
clean:
	rm -f part2 part2.tab.c part2.tab.h part2.output lex.yy.c
