.PHONY: test build install install-full uninstall clean

test:
	swift test

build:
	./scripts/build-app.sh

install:
	./install.sh

install-full:
	./install.sh --configure-macos

uninstall:
	./uninstall.sh

clean:
	rm -rf .build build
