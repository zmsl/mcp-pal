LUA_BIN := .lua/bin
PY := .lua/venv/bin/python

.PHONY: bootstrap lint test tools-test check icons

bootstrap:
	scripts/bootstrap.sh

lint:
	$(LUA_BIN)/luacheck src tests

test:
	$(LUA_BIN)/busted

# unittest discovery exits 5 on a directory with no tests, so run it only where test_*.py exist.
tools-test:
	@for d in art tools; do \
		if ls $$d/test_*.py >/dev/null 2>&1; then $(PY) -m unittest discover -s $$d -p 'test_*.py' || exit 1; fi; \
	done

check: lint test tools-test


icons:
	$(PY) art/render_icons.py
