BIN   := $(CURDIR)/idoff
PLIST := $(HOME)/Library/LaunchAgents/com.user.idoff.plist

idoff: idoff.swift
	swiftc -O idoff.swift -o idoff

# Build, then run `idoff watch` at every login.
install: idoff
	sed 's|__BIN__|$(BIN)|' com.user.idoff.plist.in > $(PLIST)
	launchctl unload $(PLIST) 2>/dev/null || true
	launchctl load $(PLIST)

uninstall:
	launchctl unload $(PLIST) 2>/dev/null || true
	rm -f $(PLIST)
	./idoff on 2>/dev/null || true

.PHONY: install uninstall
