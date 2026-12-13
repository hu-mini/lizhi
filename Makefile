DEST ?= $(HOME)/Applications
.PHONY: install
install:
	@set -eu; \
	mkdir -p "$(DEST)"; \
	target="$(DEST)/Lychee.app"; \
	if test -e "$$target" || test -L "$$target"; then echo "已有 $$target ，未覆盖。请先在访达里给旧版改名。"; exit 1; fi; \
	tmp=$$(mktemp -d "$(DEST)/.lychee-build.XXXXXXXX"); \
	bash build.sh "$$tmp"; \
	codesign --verify --strict --deep "$$tmp/Lychee.app"; \
	mv -n "$$tmp/Lychee.app" "$$target"; \
	rmdir "$$tmp"; \
	echo "已生成 $$target"; \
	open "$$target"
