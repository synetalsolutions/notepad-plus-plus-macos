.PHONY: build libs dmg mas test run clean regenerate

APP := macos/build/Notepad++.app

build:
	./macos/build_app.sh

libs:
	./macos/build_libs.sh

dmg:
	./macos/build_dmg.sh

mas:
	./macos/build_mas.sh

test: build
	./$(APP)/Contents/MacOS/Notepad++ --self-test

run: build
	open ./$(APP)

clean:
	rm -rf macos/build

regenerate:
	python3 macos/tools/gen_ui_assets.py
