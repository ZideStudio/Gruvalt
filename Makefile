SHELL  := /bin/bash
GODOT  := /Applications/Godot.app/Contents/MacOS/Godot
BUTLER := butler
GAME   := zidestudio/gruvalt
# App ID Steam du jeu (réglage de GodotSteam) : 480 (Spacewar) tant que la page Steam n'existe pas.
APP_ID := $(shell sed -n 's/^initialization\/app_data\/app_id=\([0-9]*\)$$/\1/p' project.godot)
VERSION = $(shell sed -n 's/^config\/version="\(.*\)"$$/\1/p' project.godot)

# Export : make build (version à incrémenter, toutes les plateformes dans build/), make deploy (itch.io par butler),
# make build-and-deploy.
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

## Version à incrémenter (question), puis export de toutes les plateformes dans build/.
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
	sed -i '' "s/^config\/version=\".*\"$$/config\/version=\"$$new\"/" project.godot; \
	echo "Version : $$new"; \
	for p in $(PLATFORMS); do \
		IFS='|' read preset dir file <<< "$$p"; \
		echo "== $$preset =="; \
		rm -rf "build/$$dir"; mkdir -p "build/$$dir"; \
		"$(GODOT)" --headless --path . --export-release "$$preset" "build/$$dir/$$file"; \
		[ -f "build/$$dir/$$file" ] || { echo "Export $$preset échoué"; exit 1; }; \
	done; \
	printf "$(APP_ID)" > build/windows/steam_appid.txt; \
	rm -f build/Gruvalt-windows-x64.zip; \
	(cd build/windows && zip -qr ../Gruvalt-windows-x64.zip .); \
	echo "Prêt dans build/ ($$new)"

## Envoi sur itch.io (butler) de ce que build a préparé, à la version de project.godot.
deploy:
	@set -e; \
	version="$(VERSION)"; \
	for u in $(UPLOADS); do \
		IFS='|' read src channel <<< "$$u"; \
		[ -e "$$src" ] || { echo "$$src absent : make build d'abord"; exit 1; }; \
		"$(BUTLER)" push "$$src" $(GAME):$$channel --userversion "$$version"; \
	done

build-and-deploy: build deploy
