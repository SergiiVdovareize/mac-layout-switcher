.PHONY: test build install install-full install-release uninstall clean

test:
	swift test

build:
	./scripts/build-app.sh

install:
	./install.sh

install-full:
	./install.sh --configure-macos

install-release:
	./scripts/install-release.sh --configure-macos

uninstall:
	./uninstall.sh

clean:
	rm -rf .build build
