SHELL := /bin/zsh

.PHONY: build install dmg reset-tcc run stop status clean

BUNDLE_ID := com.maxon.AltShiftInputSwitcher
APP_NAME := AltShiftInputSwitcher
APP := /Applications/$(APP_NAME).app
LAUNCH_AGENT := $(HOME)/Library/LaunchAgents/$(BUNDLE_ID).plist

build:
	./scripts/build.sh

install:
	./scripts/install.sh

dmg:
	./scripts/package_dmg.sh

reset-tcc:
	tccutil reset Accessibility "$(BUNDLE_ID)" 2>/dev/null || true
	tccutil reset ListenEvent "$(BUNDLE_ID)" 2>/dev/null || true

run:
	open -a "$(APP)"

stop:
	launchctl bootout "gui/$(shell id -u)" "$(LAUNCH_AGENT)" 2>/dev/null || true
	pkill -x "$(APP_NAME)" 2>/dev/null || true

status:
	@pgrep -fl "$(APP_NAME)" || true
	@launchctl print "gui/$(shell id -u)/$(BUNDLE_ID)" 2>/dev/null | sed -n '1,24p' || true
	@codesign -dv "$(APP)" 2>&1 | sed -n '1,12p' || true

clean:
	rm -rf build
