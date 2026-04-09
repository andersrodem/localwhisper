BINARY_PATH = .build/release/LocalWhisper
APP_BUNDLE = build/LocalWhisper.app
ENTITLEMENTS = Resources/LocalWhisper.entitlements
INSTALL_PATH = /Applications/LocalWhisper.app

.PHONY: build bundle run install uninstall clean

build:
	swift build -c release

bundle: build
	@mkdir -p $(APP_BUNDLE)/Contents/MacOS
	@mkdir -p $(APP_BUNDLE)/Contents/Resources
	@cp $(BINARY_PATH) $(APP_BUNDLE)/Contents/MacOS/LocalWhisper
	@cp Resources/Info.plist $(APP_BUNDLE)/Contents/
	@cp Resources/AppIcon.icns $(APP_BUNDLE)/Contents/Resources/ 2>/dev/null || true

run: bundle
	@codesign --force --sign - --entitlements $(ENTITLEMENTS) $(APP_BUNDLE)
	@open $(APP_BUNDLE)

install: bundle
	@rm -rf $(INSTALL_PATH)
	@cp -r $(APP_BUNDLE) $(INSTALL_PATH)
	@codesign --force --sign - --entitlements $(ENTITLEMENTS) $(INSTALL_PATH)
	@echo "Installed to $(INSTALL_PATH)"

uninstall:
	@rm -rf $(INSTALL_PATH)
	@echo "Removed $(INSTALL_PATH)"

clean:
	swift package clean
	rm -rf build/
