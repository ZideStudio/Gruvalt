GODOT  := /Applications/Godot.app/Contents/MacOS/Godot
BUTLER := /Users/jules/Downloads/butler-darwin-arm64/butler
TARGET := zidestudio/gruvalt:windows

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
	rm -rf build/windows; mkdir -p build/windows; \
	"$(GODOT)" --headless --path . --export-release "Windows" build/windows/Gruvalt.exe; \
	"$(BUTLER)" push build/windows $(TARGET) --userversion $$new
