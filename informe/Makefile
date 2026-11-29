# Compila el informe. Se corre en el host (latexmk/pdflatex no están en la imagen del curso).
#
#   make          compila y deja informe.pdf al lado del .tex
#   make watch    recompila cada vez que se guarda el .tex
#   make pages    cuántas páginas tiene (el enunciado pide 2 a 3)
#   make clean    borra los archivos auxiliares (build/)
#   make distclean  además borra informe.pdf
#
# Los auxiliares (.aux, .log, .fls, ...) van a build/, que está en .gitignore.

TEX   := informe.tex
NAME  := $(basename $(TEX))
OUT   := build
LATEXMK := latexmk -pdf -outdir=$(OUT) -interaction=nonstopmode -halt-on-error -file-line-error

.PHONY: all watch pages clean distclean

all: $(NAME).pdf

# latexmk decide solo si hace falta recompilar (sigue los \input y los archivos incluidos).
$(NAME).pdf: FORCE
	@$(LATEXMK) $(TEX) > $(OUT).log 2>&1 || { grep -E '^.*:[0-9]+:|^!' $(OUT)/$(NAME).log | head -20; echo "Falló la compilación: ver $(OUT)/$(NAME).log"; exit 1; }
	@cp $(OUT)/$(NAME).pdf $@
	@rm -f $(OUT).log
	@echo "-> $@ ($$(pdfinfo $@ | awk '/^Pages:/ {print $$2}') páginas)"

watch:
	$(LATEXMK) -pvc -view=none $(TEX)

pages:
	@pdfinfo $(NAME).pdf | awk '/^Pages:/ {print $$2 " páginas"}'

clean:
	rm -rf $(OUT) $(OUT).log

distclean: clean
	rm -f $(NAME).pdf

FORCE:
