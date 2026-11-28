.PHONY: all setup-build portable release publish exe installer clean stop test help

UNAME_S := $(shell uname -s 2>/dev/null)

ifeq ($(UNAME_S),Linux)
PS ?= powershell.exe
WIN_PYTHON := $(shell powershell.exe -NoProfile -Command '$$p=Get-ChildItem "$$env:LOCALAPPDATA\Programs\Python\Python*\python.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName; Write-Output $$p' 2>/dev/null | tr -d '\r')
WIN_PYTHON_WSL := $(shell wslpath '$(WIN_PYTHON)' 2>/dev/null)
WIN_ISCC := $(shell powershell.exe -NoProfile -Command '$$candidates=@("$$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "$$env:ProgramFiles\Inno Setup 6\ISCC.exe", "$${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"); $$p=$$candidates | Where-Object { Test-Path $$_ } | Select-Object -First 1; Write-Output $$p' 2>/dev/null | tr -d '\r')
ifneq ($(strip $(WIN_ISCC)),)
WIN_ISCC_WSL := $(shell wslpath '$(WIN_ISCC)' 2>/dev/null)
else
WIN_ISCC_WSL :=
endif
PYTHON ?= $(WIN_PYTHON_WSL)
ISCC ?= $(WIN_ISCC_WSL)
ARTIFACT_DIR ?= dist/release
GH ?= gh
GH_REPOSITORY ?= ha850411/autokeyboard
APP_VERSION = $(shell "$(PYTHON)" -c "from pathlib import Path; print(Path('version.txt').read_text(encoding='utf-8').strip())")
RELEASE_TAG = v$(APP_VERSION)
RM_BUILD = rm -rf build dist/AutoKeyboard dist/AutoKeyboard.exe installer/AutoKeyboard_Setup.exe
PUBLISH_RELEASE = rm -rf "$(ARTIFACT_DIR)" && mkdir -p "$(ARTIFACT_DIR)" && cp -R dist/AutoKeyboard "$(ARTIFACT_DIR)/AutoKeyboard" && cp installer/AutoKeyboard_Setup.exe "$(ARTIFACT_DIR)/AutoKeyboard_Setup.exe"
STOP_APP = $(PS) -NoProfile -ExecutionPolicy Bypass -Command 'Get-Process AutoKeyboard -ErrorAction SilentlyContinue | Where-Object { $$_.Path -like "*\dist\AutoKeyboard\AutoKeyboard.exe" -or $$_.Path -like "*\dist\AutoKeyboard.exe" } | Stop-Process -Force -ErrorAction SilentlyContinue; exit 0'
else
PS ?= powershell
PYTHON ?= python
ISCC ?= $(LOCALAPPDATA)\Programs\Inno Setup 6\ISCC.exe
ARTIFACT_DIR ?= dist/release
GH ?= gh
GH_REPOSITORY ?= ha850411/autokeyboard
APP_VERSION = $(shell "$(PYTHON)" -c "from pathlib import Path; print(Path('version.txt').read_text(encoding='utf-8').strip())")
RELEASE_TAG = v$(APP_VERSION)
RM_BUILD = powershell -NoProfile -ExecutionPolicy Bypass -Command "Remove-Item -Recurse -Force build, dist\AutoKeyboard -ErrorAction SilentlyContinue; Remove-Item -Force dist\AutoKeyboard.exe, installer\AutoKeyboard_Setup.exe -ErrorAction SilentlyContinue"
PUBLISH_RELEASE = powershell -NoProfile -ExecutionPolicy Bypass -Command "Remove-Item -Recurse -Force '$(ARTIFACT_DIR)' -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force '$(ARTIFACT_DIR)' | Out-Null; Copy-Item -Recurse -Force 'dist\AutoKeyboard' '$(ARTIFACT_DIR)\AutoKeyboard'; Copy-Item -Force 'installer\AutoKeyboard_Setup.exe' '$(ARTIFACT_DIR)\AutoKeyboard_Setup.exe'"
STOP_APP = $(PS) -NoProfile -ExecutionPolicy Bypass -Command "Get-Process AutoKeyboard -ErrorAction SilentlyContinue | Where-Object { $$_.Path -like '*\dist\AutoKeyboard\AutoKeyboard.exe' -or $$_.Path -like '*\dist\AutoKeyboard.exe' } | Stop-Process -Force -ErrorAction SilentlyContinue; exit 0"
endif

all: release

setup-build:
	"$(PYTHON)" -m pip install -r requirements-build.txt

portable: exe
	@echo Portable build: dist/AutoKeyboard/AutoKeyboard.exe

release: installer
	$(PUBLISH_RELEASE)
	@echo Release artifacts: $(ARTIFACT_DIR)

publish: release
	$(GH) release create "$(RELEASE_TAG)" "$(ARTIFACT_DIR)/AutoKeyboard_Setup.exe" --repo "$(GH_REPOSITORY)" --title "AutoKeyboard $(RELEASE_TAG)" --generate-notes --latest
	@echo Published $(RELEASE_TAG) to https://github.com/$(GH_REPOSITORY)/releases/tag/$(RELEASE_TAG)

help:
	@echo "make setup-build - Install Python packages needed to run and build the app"
	@echo "make portable  - Build the portable app folder under dist/AutoKeyboard"
	@echo "make release   - Build both packages under dist/release"
	@echo "make publish   - Build and publish the installer as a GitHub Release (bump version.txt first)"
	@echo "make test      - Run the unittest suite"
	@echo "make clean     - Remove generated build outputs"
	@echo "Set PYTHON, ISCC, GH, or GH_REPOSITORY on the make command to override tool locations/repository"

stop:
	$(STOP_APP)

exe: stop
	"$(PYTHON)" -m PyInstaller AutoKeyboard.spec --clean --noconfirm

installer: exe
	@$(PS) -NoProfile -Command "if ([string]::IsNullOrWhiteSpace('$(ISCC)')) { Write-Error 'Inno Setup compiler not found; install it or pass ISCC=...'; exit 1 }"
	"$(ISCC)" installer.iss

clean:
	$(RM_BUILD)
test:
	"$(PYTHON)" -m unittest discover -s tests
