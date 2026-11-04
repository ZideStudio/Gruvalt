SHELL  := /bin/bash
GODOT  := /Applications/Godot.app/Contents/MacOS/Godot
BUTLER := /Users/jules/Downloads/butler-darwin-arm64/butler
GAME   := zidestudio/gruvalt

PLATFORMS := \
	"Windows|windows|Gruvalt.exe|windows" \
	"Windows ARM64|windows-arm64|Gruvalt.exe|windows-arm64" \
	"Linux|linux|Gruvalt.x86_64|linux" \
	"Linux ARM64|linux-arm64|Gruvalt.arm64|linux-arm64" \
	"macOS|macos|Gruvalt.zip|mac"

.PHONY: build-and-deploy

build-and-deploy:
	@set -e; \
	current=$$(sed -n 's/^config\/version="\(.*\)"$$/\1/p' project.godot); \
	[ -n "$$current" ] || { echo "Version introuvable dans project.godot"; exit 1; }; \
	echo "Version actuelle : $$current"; \
	major=$$(echo $$current | cut -d. -f1); \
	minor=$$(echo $$current | cut -d. -f2); \
	patch=$$(echo $$current | cut -d. -f3); \
	echo "Incrémenter :"; \
	echo "  1) fixe   -> $$major.$$minor.$$((patch + 1))"; \
	echo "  2) mineur -> $$major.$$((minor + 1)).0"; \
	echo "  3) majeur -> $$((major + 1)).0.0"; \
	printf "Choix [1-3] : "; read choice; \
	case $$choice in \
		1) new="$$major.$$minor.$$((patch + 1))" ;; \
		2) new="$$major.$$((minor + 1)).0" ;; \
		3) new="$$((major + 1)).0.0" ;; \
		*) echo "Choix invalide"; exit 1 ;; \
	esac; \
	sed -i '' "s/^config\/version=\".*\"$$/config\/version=\"$$new\"/" project.godot; \
	echo "Nouvelle version : $$new"; \
	for p in $(PLATFORMS); do \
		IFS='|' read preset dir file channel <<< "$$p"; \
		echo "== $$preset =="; \
		rm -rf "build/$$dir"; mkdir -p "build/$$dir"; \
		"$(GODOT)" --headless --path . --export-release "$$preset" "build/$$dir/$$file"; \
		[ -f "build/$$dir/$$file" ] || { echo "Export $$preset échoué"; exit 1; }; \
	done; \
	for p in $(PLATFORMS); do \
		IFS='|' read preset dir file channel <<< "$$p"; \
		src="build/$$dir"; [ "$$channel" = mac ] && src="build/$$dir/$$file"; \
		"$(BUTLER)" push "$$src" $(GAME):$$channel --userversion $$new; \
	done
