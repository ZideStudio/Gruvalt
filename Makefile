SHELL  := /bin/bash
GODOT  := /Applications/Godot.app/Contents/MacOS/Godot
BUTLER := butler
GAME   := zidestudio/gruvalt
# App ID Steam du jeu (réglage de GodotSteam) : 480 (Spacewar) tant que la page Steam n'existe pas.
APP_ID := $(shell sed -n 's/^initialization\/app_data\/app_id=\([0-9]*\)$$/\1/p' project.godot)
EDITION := scripts/core/edition.gd
VERSION = $(shell sed -n 's/^config\/version="\(.*\)"$$/\1/p' project.godot)

# Export : make build (version à incrémenter et édition, toutes les plateformes dans build/), make deploy (itch.io par
# butler), make build-and-deploy.
# - Édition (scripts/core/edition.gd) : jeu complet, démo ou bêta fermée ; demandée, ou make build MODE=complet|demo|beta.
#   Écrite dans Edition.BUILT le temps de l'export, puis remise à "" même s'il échoue : le dépôt n'en a jamais. La démo et
#   la bêta s'exportent en débogage, sans la console qui va avec (export_console_wrapper) : en « release », Godot avale les
#   erreurs de script et les logs des testeurs ne les verraient jamais ; mesuré, pas plus lent. Notée dans build/MODE.
#   Mêmes canaux itch.io pour toutes : une démo envoyée y remplace la bêta.
# - Version X.Y.Z dans application/config/version (project.godot) seulement : les préréglages la reprennent (champs vides).
# - Windows : application/modify_resources=true, sinon l'exe garde l'icône de Godot et n'a pas de version ; icône de
#   l'exe : application/icon = logo/gruvalt_icon.ico (16 à 256 px, tirée de gruvalt_icon.png, à régénérer si elle change).
# - Windows x64 sur itch.io : un zip (Gruvalt-windows-x64.zip : exe, DLL de Steam, steam_appid.txt). Windows ARM64 :
#   Gruvalt-arm64.exe seul, sans GodotSteam (pas de bibliothèque ARM), donc sans multijoueur.
# - Jamais steam_appid.txt dans une version publiée sur Steam.
# - steam-test (déclarée, pas encore écrite) : builds de test multijoueur à la racine (Gruvalt.app, Gruvalt.exe avec ses
#   DLL de Steam et steam_appid.txt, ignorés par git).
# - include_filter (export_presets.cfg) : data/*.json ; un autre fichier lu par FileAccess doit y être ajouté.
# - logo/ : gruvalt_full_white.png = écran de démarrage (application/boot_splash, fond noir, repris par LoadingScreen),
#   gruvalt_full.png passé en blanc ; gruvalt_icon.png = icône de la fenêtre et des exécutables (application/config/icon),
#   le G de gruvalt_g.png sur un carré blanc arrondi.

# préréglage | dossier dans build/ | fichier exporté
PLATFORMS := \
	"Windows|windows|Gruvalt-x64.exe" \
	"Windows ARM64|windows-arm64|Gruvalt-arm64.exe" \
	"Linux|linux|Gruvalt.x86_64" \
	"Linux ARM64|linux-arm64|Gruvalt.arm64" \
	"macOS|macos|Gruvalt.zip"

# ce qui part sur itch.io | canal
UPLOADS := \
	"build/Gruvalt-windows-x64.zip|windows" \
	"build/windows-arm64/Gruvalt-arm64.exe|windows-arm64" \
	"build/linux|linux" \
	"build/linux-arm64|linux-arm64" \
	"build/macos/Gruvalt.zip|mac"

.PHONY: build deploy build-and-deploy steam-test

## Version à incrémenter et édition (questions), puis export de toutes les plateformes dans build/.
## Windows x64 : l'exe et les DLL de Steam (multijoueur) ne tiennent pas en un fichier (Windows ne charge une DLL que
## depuis le disque) : un zip, avec steam_appid.txt tant que le jeu n'a pas son App ID. Windows ARM64 : GodotSteam n'y
## existe pas, un exe seul (sans multijoueur).
build:
	@set -e; \
	current="$(VERSION)"; \
	[ -n "$$current" ] || { echo "Version introuvable dans project.godot"; exit 1; }; \
	echo "Version actuelle : $$current"; \
	major=$$(echo $$current | cut -d. -f1); \
	minor=$$(echo $$current | cut -d. -f2); \
	patch=$$(echo $$current | cut -d. -f3); \
	echo "Incrémenter :"; \
	echo "  0) garder -> $$current"; \
	echo "  1) fixe   -> $$major.$$minor.$$((patch + 1))"; \
	echo "  2) mineur -> $$major.$$((minor + 1)).0"; \
	echo "  3) majeur -> $$((major + 1)).0.0"; \
	printf "Choix [0-3] : "; read choice; \
	case $$choice in \
		0) new="$$current" ;; \
		1) new="$$major.$$minor.$$((patch + 1))" ;; \
		2) new="$$major.$$((minor + 1)).0" ;; \
		3) new="$$((major + 1)).0.0" ;; \
		*) echo "Choix invalide"; exit 1 ;; \
	esac; \
	mode="$(MODE)"; \
	if [ -z "$$mode" ]; then \
		echo "Édition :"; \
		echo "  0) complète"; \
		echo "  1) démo"; \
		echo "  2) bêta fermée"; \
		printf "Choix [0-2] : "; read choice; \
		case $$choice in \
			0) mode=complet ;; \
			1) mode=demo ;; \
			2) mode=beta ;; \
			*) echo "Choix invalide"; exit 1 ;; \
		esac; \
	fi; \
	case $$mode in \
		complet) built="" ;; \
		demo|beta) built="$$mode" ;; \
		*) echo "MODE inconnu : $$mode (complet, demo ou beta)"; exit 1 ;; \
	esac; \
	sed -i '' "s/^config\/version=\".*\"$$/config\/version=\"$$new\"/" project.godot; \
	echo "Version : $$new, édition : $$mode"; \
	mkdir -p build; echo "$$mode" > build/MODE; \
	cp export_presets.cfg build/presets.keep; \
	trap 'cp build/presets.keep export_presets.cfg; sed -i "" "s/^const BUILT := .*/const BUILT := \"\"/" $(EDITION)' EXIT; \
	sed -i '' "s/^const BUILT := .*/const BUILT := \"$$built\"/" $(EDITION); \
	grep -qx "const BUILT := \"$$built\"" $(EDITION) || { echo "Edition.BUILT introuvable"; exit 1; }; \
	kind=release; \
	if [ -n "$$built" ]; then \
		kind=debug; \
		perl -ni -e 'next if m|^debug/export_console_wrapper|; print; print "debug/export_console_wrapper=0\n" if m|^custom_template/debug=|' export_presets.cfg; \
	fi; \
	for p in $(PLATFORMS); do \
		IFS='|' read preset dir file <<< "$$p"; \
		echo "== $$preset =="; \
		rm -rf "build/$$dir"; mkdir -p "build/$$dir"; \
		"$(GODOT)" --headless --path . --export-$$kind "$$preset" "build/$$dir/$$file"; \
		[ -f "build/$$dir/$$file" ] || { echo "Export $$preset échoué"; exit 1; }; \
	done; \
	printf "$(APP_ID)" > build/windows/steam_appid.txt; \
	rm -f build/Gruvalt-windows-x64.zip; \
	(cd build/windows && zip -qr ../Gruvalt-windows-x64.zip .); \
	echo "Prêt dans build/ ($$new, édition : $$mode)"

## Envoi sur itch.io (butler) de ce que build a préparé, à la version de project.godot.
deploy:
	@set -e; \
	version="$(VERSION)"; \
	echo "Envoi de la version $$version, édition : $$(cat build/MODE 2>/dev/null || echo inconnue)"; \
	for u in $(UPLOADS); do \
		IFS='|' read src channel <<< "$$u"; \
		[ -e "$$src" ] || { echo "$$src absent : make build d'abord"; exit 1; }; \
		"$(BUTLER)" push "$$src" $(GAME):$$channel --userversion "$$version"; \
	done

build-and-deploy: build deploy
