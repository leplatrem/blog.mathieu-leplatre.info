PELICAN := uv run pelican
GITHUB_PAGES_BRANCH := gh-pages
REPO_SLUG := leplatrem/blog.mathieu-leplatre.info

.PHONY: help html serve publish github clean

help:
	@echo 'make html      generate the site in output/'
	@echo 'make serve     serve and regenerate on changes at http://localhost:8000'
	@echo 'make publish   generate using production settings'
	@echo 'make github    publish to the gh-pages branch'
	@echo 'make clean     remove the generated files'

html:
	$(PELICAN) -s pelicanconf.py

serve:
	$(PELICAN) --listen --autoreload -s pelicanconf.py

publish:
	$(PELICAN) -s publishconf.py

github: publish
	uv run ghp-import -m "Generate Pelican site" -b $(GITHUB_PAGES_BRANCH) output
	@git push -fq https://$(GH_TOKEN)@github.com/$(REPO_SLUG).git $(GITHUB_PAGES_BRANCH) > /dev/null

clean:
	rm -rf output
