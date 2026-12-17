.PHONY: build run test clean

build:
	bash scripts/build-macos.sh

run:
	bash scripts/run-macos.sh

test:
	swift test

clean:
	rm -rf .build dist YouAI.xcodeproj
