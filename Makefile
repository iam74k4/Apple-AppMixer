# Mixaround — SwiftPM の実行ファイルから動く .app を組み立てる。
#
# Xcode プロジェクトは不要。macOS 14.4+ / Swift 5.9+ で:
#
#   開発
#     make run                    ビルド → .app 生成 → 署名 → 起動
#     make test                   自動テスト（swift test）
#     make bundle                 .app を dist/ に生成するだけ
#     make clean
#
#   App Store の素材
#     make screenshots            スクリーンショットを marketing/screenshots/build/ に書き出す
#     make preview-video          アプリプレビュー（動画）を marketing/preview/build/ に撮る
#
#   版とタグ（scripts/version.sh。全リポジトリで同じ決まり）
#     make version                いまの版を表示する
#     make check-version          Info.plist と CHANGELOG の先頭の見出しが同じ版か確かめる
#     make check-tag              main の先頭にリリースのタグを打てるか確かめるだけ（何も打たない）
#     make tag                    main の先頭に v<版> を打って push する（App Store の審査に出る）
#
#   紹介用の素材（作品のページ）
#     make demo-video             デモ動画を marketing/demo/build/ に書き出す
#
#   リリース（Mac App Store）
#     make clean                  前回の残りを消してから作り直す
#     make run-sandboxed          サンドボックスを有効にして起動（動作確認用）
#     make mas     MAS_IDENTITY="Apple Distribution: 名前 (TEAMID)" \
#                  MAS_INSTALLER_IDENTITY="3rd Party Mac Developer Installer: 名前 (TEAMID)" \
#                  PROVISION_PROFILE=Mixaround.provisionprofile
#
# TCC（システム音声録音）の許可とログイン項目の登録は「署名 ID」に紐づく。
# ad-hoc 署名（IDENTITY=-）だと再ビルドの度に ID が変わり、毎回聞き直される。

APP_NAME  := Mixaround
CONFIG    := release
BUILD_DIR := .build/$(CONFIG)
DIST      := dist
APP       := $(DIST)/$(APP_NAME).app
CONTENTS  := $(APP)/Contents

# Info.plist を唯一の出所にしてバージョンを取り出す。
VERSION := $(shell /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" bundle/Info.plist 2>/dev/null)

# CFBundleVersion は「前に送ったものより必ず大きい」ことが求められる。手で上げると上げ忘れ、
# 版から導くと、同じ版を出し直したとき（リジェクト後など）に番号が重なって App Store Connect に弾かれる。
# いまの時刻（1970 年からの分）を番号にすれば、手元でも CI でも、後から作ったほうが必ず大きい。
# := で一度だけ読むのは、1 回の make の途中で分が変わっても番号を変えないため。
ifeq ($(origin BUILD_NUMBER), undefined)
BUILD_NUMBER := $(shell ./scripts/version.sh build-number)
endif

# 開発中の署名。既定は ad-hoc。提出用は下の MAS_IDENTITY を使う。
IDENTITY ?= -

# Mac App Store 用。開発用とは証明書もパッケージの形も別。
MAS_IDENTITY ?=
MAS_INSTALLER_IDENTITY ?=
PROVISION_PROFILE ?=
MAS_APP := $(DIST)/mas/$(APP_NAME).app
PKG     := $(DIST)/$(APP_NAME)-$(VERSION).pkg

# App Store の署名には、バンドル ID とチーム ID を焼いたエンタイトルメントが要る。
# 署名 ID の末尾の括弧がチーム ID なので、そこから取り出す（渡し忘れを減らす）。
TEAM_ID  ?= $(shell echo "$(MAS_IDENTITY)" | sed -n 's/.*(\([A-Z0-9]*\))$$/\1/p')
BUNDLE_ID := $(shell /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" bundle/Info.plist 2>/dev/null)
# 提出時だけ使う、組み立て済みのエンタイトルメント。
MAS_ENTITLEMENTS := $(DIST)/mas/entitlements.plist

.PHONY: all build test bundle icon sign run clean version check-version check-tag tag run-sandboxed mas check-mas screenshots preview-video demo-video

# 署名やアーカイブは同じ .app を触るため、並列に走らせると壊れる。
.NOTPARALLEL:

all: sign

# 版の読み方・タグの打ち方・ビルド番号の付け方は、どのリポジトリでも同じ scripts/version.sh の 1 か所に寄せている。
version:
	@./scripts/version.sh show

# 版が読めないまま進むと、名前が Mixaround-.pkg の提出物ができてしまう。
# CHANGELOG とずれていれば、App Store のリリースノートが別の版のものになる。
check-version:
	@if [ -z "$(VERSION)" ]; then \
		echo "error: bundle/Info.plist から CFBundleShortVersionString を読めません。"; exit 1; \
	fi
	@./scripts/version.sh files

# リリースのタグ。ふだんは auto-release.yml が main へのマージで打つ。手で打つのは、develop を通さずに
# main へ入れた直しを出すとき。見るのは手元のブランチではなく origin/main の先頭なので、develop にいるまま打てる。
# release.yml も同じスクリプト（verify）を最初に通す。
check-tag:
	@./scripts/version.sh check

tag:
	@./scripts/version.sh tag $(if $(filter 1 YES yes,$(YES)),--yes)

# Process Tap API は macOS 14.4 SDK 以降でしか解決できない（Xcode 15.3+）。
# 古い SDK だと "cannot find 'CATapDescription' in scope" になるため事前に検査する。
build:
	@sdk="$$(xcrun --show-sdk-version 2>/dev/null)"; \
	major="$${sdk%%.*}"; minor="$$(echo "$$sdk" | cut -d. -f2)"; minor="$${minor:-0}"; \
	if [ -z "$$sdk" ] || [ "$$major" -lt 14 ] || { [ "$$major" -eq 14 ] && [ "$$minor" -lt 4 ]; }; then \
		echo "error: macOS 14.4 SDK 以降が必要です (Xcode 15.3+)。検出: $${sdk:-none}"; exit 1; \
	fi
	swift build -c $(CONFIG)

# 自動テスト。HAL に触らない純粋な判断（一覧の組み立て、本体アプリの解決、
# ゲインとバランス、保存形式）を Tests/MixaroundTests で試す。
test:
	swift test
	python3 -m unittest discover -s scripts -p 'test_*.py'

# PNG 一式（bundle/icon/AppIcon.iconset）から .icns を作る。iconutil は macOS 専用。
icon:
	@if [ ! -f bundle/icon/AppIcon.icns ]; then \
		iconutil -c icns bundle/icon/AppIcon.iconset -o bundle/icon/AppIcon.icns && \
		echo "Icon -> bundle/icon/AppIcon.icns"; \
	fi

bundle: check-version build icon
	@rm -rf "$(APP)"
	@mkdir -p "$(CONTENTS)/MacOS" "$(CONTENTS)/Resources"
	@cp bundle/Info.plist "$(CONTENTS)/Info.plist"
	@/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(BUILD_NUMBER)" "$(CONTENTS)/Info.plist"
	@cp bundle/icon/AppIcon.icns "$(CONTENTS)/Resources/AppIcon.icns"
	@# 画面の翻訳（en.lproj / ja.lproj）。
	@cp -R bundle/*.lproj "$(CONTENTS)/Resources/"
	@cp "$(BUILD_DIR)/$(APP_NAME)" "$(CONTENTS)/MacOS/$(APP_NAME)"
	@printf 'APPL????' > "$(CONTENTS)/PkgInfo"
	@echo "Bundled -> $(APP) (version $(VERSION), build $(BUILD_NUMBER))"

sign: bundle
	@codesign --force --timestamp \
		--sign "$(IDENTITY)" \
		--entitlements bundle/$(APP_NAME).entitlements \
		"$(APP)"
	@echo "Signed with identity: $(IDENTITY)"
	@codesign --verify --strict --verbose=2 "$(APP)"

run: sign
	@echo "Launching $(APP) ..."
	@open "$(APP)"

# --- Mac App Store ---------------------------------------------------------
#
# 提出には開発用とは別の証明書が要る（Apple Distribution と 3rd Party Mac
# Developer Installer の 2 枚）。App Sandbox を付け、pkg にして提出する。

# サンドボックスを有効にして起動する。App Store 版が成立するかを見るための的。
# Process Tap と集約デバイスの生成がここで通らなければ、App Store には出せない。
#
#   make run-sandboxed IDENTITY="Mixaround Dev"
#   log stream --predicate 'subsystem == "com.iam74k4.AppMixer"'
run-sandboxed: bundle
	@codesign --force --sign "$(IDENTITY)" \
		--entitlements bundle/$(APP_NAME).mas.entitlements \
		"$(APP)"
	@codesign --display --entitlements - "$(APP)" 2>&1 | grep -q app-sandbox \
		&& echo "App Sandbox: 有効" || echo "App Sandbox: 付いていません"
	@echo "Launching $(APP) (sandboxed) ..."
	@open "$(APP)"

check-mas:
	@if [ -z "$(MAS_IDENTITY)" ] || [ -z "$(MAS_INSTALLER_IDENTITY)" ]; then \
		echo "error: App Store 用の署名 ID が要ります。"; \
		echo '       make mas MAS_IDENTITY="Apple Distribution: 名前 (TEAMID)" \'; \
		echo '                MAS_INSTALLER_IDENTITY="3rd Party Mac Developer Installer: 名前 (TEAMID)" \'; \
		echo '                PROVISION_PROFILE=Mixaround.provisionprofile'; exit 1; \
	fi
	@if [ -z "$(PROVISION_PROFILE)" ] || [ ! -f "$(PROVISION_PROFILE)" ]; then \
		echo "error: プロビジョニングプロファイルが要ります（PROVISION_PROFILE）。"; \
		echo "       App Store Connect で作成したものを指定してください。"; exit 1; \
	fi
	@if [ -z "$(TEAM_ID)" ]; then \
		echo "error: チーム ID を取り出せませんでした。"; \
		echo '       MAS_IDENTITY を "Apple Distribution: 名前 (TEAMID)" の形で渡すか、'; \
		echo "       TEAM_ID=<TEAMID> を直接指定してください。"; exit 1; \
	fi

# 提出用の .pkg を作る。
mas: check-mas bundle
	@rm -rf "$(DIST)/mas"
	@mkdir -p "$(DIST)/mas"
	@cp -R "$(APP)" "$(MAS_APP)"
	@cp "$(PROVISION_PROFILE)" "$(MAS_APP)/Contents/embedded.provisionprofile"
	@# ブラウザでダウンロードしたファイルには com.apple.quarantine が付く。
	@# 残したまま .pkg にすると ITMS-91109 でアップロードが弾かれるため、ここで剥がす。
	@xattr -cr "$(MAS_APP)"
	@# コピー元の権限が厳しすぎると、そのまま持ち込まれて 90255（root専用ファイル）で
	@# 弾かれる。アプリ内のファイルは全ユーザー可読が必須のため、ここで正規化する。
	@chmod 644 "$(MAS_APP)/Contents/embedded.provisionprofile"
	@# App Store の署名には application-identifier と team-identifier が要る。
	@# 無いまま提出すると、アップロードの検証で弾かれる。ここで足す。
	@cp bundle/$(APP_NAME).mas.entitlements "$(MAS_ENTITLEMENTS)"
	@/usr/libexec/PlistBuddy \
		-c "Add :com.apple.application-identifier string $(TEAM_ID).$(BUNDLE_ID)" \
		-c "Add :com.apple.developer.team-identifier string $(TEAM_ID)" \
		"$(MAS_ENTITLEMENTS)"
	@# App Store では Hardened Runtime ではなく App Sandbox を使う。
	@codesign --force --timestamp \
		--sign "$(MAS_IDENTITY)" \
		--entitlements "$(MAS_ENTITLEMENTS)" \
		"$(MAS_APP)"
	@codesign --verify --strict --verbose=2 "$(MAS_APP)"
	@# 焼けているか確かめる。抜けたまま提出すると、審査ではなく
	@# アップロードの段階で弾かれ、理由も分かりにくい。
	@codesign --display --entitlements - --xml "$(MAS_APP)" 2>/dev/null \
		| grep -q application-identifier \
		|| { echo "error: application-identifier が署名に入っていません。"; exit 1; }
	@rm -f "$(PKG)"
	@productbuild --component "$(MAS_APP)" /Applications \
		--sign "$(MAS_INSTALLER_IDENTITY)" "$(PKG)"
	@echo
	@echo "提出物: $(PKG)"
	@echo "この後: Transporter.app で App Store Connect へアップロードする"

# App Store 用のスクリーンショット（日本語・英語）。詳しくは marketing/screenshots/README.md。
screenshots:
	@marketing/screenshots/render.sh

# App Store のアプリプレビュー（日本語・英語）。詳しくは marketing/preview/README.md。
preview-video:
	@marketing/preview/render.sh

# OpusMeum に載せるデモ動画（アプリの実物の収録ではなく、スクリーンショットと同じ部品で
# 組んだ画面を台本どおりに動かしたもの）。詳しくは marketing/demo/README.md。
demo-video:
	@marketing/demo/render.sh

clean:
	@rm -rf .build "$(DIST)" bundle/icon/AppIcon.icns
	@echo "Cleaned."
