SWIFTC ?= xcrun swiftc
PREFIX ?= $(HOME)/.local
export MACOSX_DEPLOYMENT_TARGET = 13.0
COMMON = -swift-version 5 -O -parse-as-library -module-cache-path .build/module-cache
SOURCES := $(wildcard Sources/*.swift)

.build/kissa: $(SOURCES) Makefile
	@mkdir -p .build
	$(SWIFTC) -target $(shell uname -m)-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o $@

# One binary for Apple Silicon and Intel Macs, packaged as the installer expects.
.PHONY: dist install uninstall
dist: $(SOURCES) Makefile
	@mkdir -p .build/universal
	$(SWIFTC) -target arm64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/kissa-arm64
	$(SWIFTC) -target x86_64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/kissa-x86_64
	lipo -create .build/universal/kissa-arm64 .build/universal/kissa-x86_64 -output .build/universal/kissa
	codesign --force --sign - .build/universal/kissa
	@rm -rf dist && mkdir -p dist/kissa/bin && cp .build/universal/kissa dist/kissa/bin/
	tar -czf dist/kissa-macos.tar.gz -C dist kissa
	@shasum -a 256 dist/kissa-macos.tar.gz

install: .build/kissa
	mkdir -p "$(PREFIX)/bin"
	cp .build/kissa "$(PREFIX)/bin/kissa"
	@echo "Installed: $(PREFIX)/bin/kissa"

uninstall:
	rm -f "$(PREFIX)/bin/kissa"
