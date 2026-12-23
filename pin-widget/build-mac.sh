#!/bin/bash
# v3.36 直接使用 sennnen/plain 整套源码（MIT，见 LICENSE-plain.txt）：
# App/ Shared/ Widgets/ Config/ project.yml 原样搬入，只改中文界面与
# 标识（bundle com.donk.pinwidget、App Group group.com.donk.pinwidget、
# 名称快捷跳转、scheme pinwidget、版本 3.39/60）。主 App 旧 URL 动作
# 列表设置删净（src/main.m 只剩兼容 workflow 检查的桩，不编译）。
# 构建照 plain 的 Xcode 工程整编（xcodegen + xcodebuild），元数据由
# Xcode 同源生成，不再手工收割——v3.31-v3.35 配置选得上绑不上的
# 手工元数据嫌疑就此绕开。
# v3.44 降部署 iOS 17（代码最高 API 是 containerBackground 与
# onChange 双参，均 iOS 17）用普通 macos-26 runner 少排队；代价：
# 超大竖版尺寸（iOS 27 独有）去掉，只剩中/大号；旧单个快捷直跳
# appex（SystemShortcut 绑 iOS 27、须 Xcode 27 SDK）不再编入包，
# direct/ 源码保留不删。Today 负一屏（部署 14）保留，Xcode 编完后
# 手工编注入 PlugIns，数据仍读旧动作存档、内容冻结。16.5 测试机
# 仍装不了主 App（部署 17），主力机 27 无影响。
set -e
cd "$(dirname "$0")"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
xcodebuild -version
echo "SDK: $SDK"
if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi
# App 图标是二进制，不进推送（推送工具只收文本），编译时现生成
# 1024x1024 universal，满足 AppIcon.appiconset/Contents.json 要求
python3 tools/make_icon.py App/Assets.xcassets/AppIcon.appiconset/icon.png
test -s App/Assets.xcassets/AppIcon.appiconset/icon.png
xcodegen generate
rm -rf Payload /tmp/pinwidget-dd
xcodebuild -project PinWidget.xcodeproj -scheme PinWidget -configuration Release \
  -sdk iphoneos -derivedDataPath /tmp/pinwidget-dd \
  CODE_SIGNING_ALLOWED=NO build
APP_SRC=/tmp/pinwidget-dd/Build/Products/Release-iphoneos/PinWidget.app
test -d "$APP_SRC"
mkdir -p Payload
cp -R "$APP_SRC" Payload/
APP=Payload/PinWidget.app
ls "$APP/PlugIns"
WIDGET_APPEX="$APP/PlugIns/PinWidgetExtension.appex"
test -d "$WIDGET_APPEX"
# v3.42 启动器去掉，扩展里只剩日历+倒计时两个静态组件，无配置意图元数据
strings "$WIDGET_APPEX/PinWidgetExtension" | grep -q CHSWidgetDescriptor
strings "$WIDGET_APPEX/PinWidgetExtension" | grep -q countdown
echo "calendar+countdown widgets + transparent hook embedded"
python3 - "$APP/Info.plist" <<'EOF'
import plistlib, sys
d = plistlib.load(open(sys.argv[1], 'rb'))
assert d['CFBundleIdentifier'] == 'com.donk.pinwidget', d['CFBundleIdentifier']
assert d['CFBundleShortVersionString'] == '3.47', d['CFBundleShortVersionString']
assert d['CFBundleVersion'] == '68', d['CFBundleVersion']
print('app id/version ok', d['CFBundleIdentifier'], d['CFBundleShortVersionString'], d['CFBundleVersion'])
EOF

# Today 负一屏（我们独有，部署 14，结构保留）
mkdir -p "$APP/PlugIns/PinTodayExtension.appex"
xcrun -sdk iphoneos clang -target arm64-apple-ios14.0 -isysroot $SDK -fobjc-arc -O2 \
  -fapplication-extension \
  today/TodayViewController.m -o "$APP/PlugIns/PinTodayExtension.appex/PinTodayExtension" \
  -framework UIKit -framework Foundation -weak_framework NotificationCenter \
  -Xlinker -e -Xlinker _NSExtensionMain
cp today/Info.plist "$APP/PlugIns/PinTodayExtension.appex/Info.plist"

cp PinWidget.entitlements "$APP/PinWidget.entitlements"
cp Widgets/PlainWidgets.entitlements "$APP/PinWidgetExtension.entitlements"
cp 签名说明.txt "$APP/签名说明.txt"
cp LICENSE-plain.txt "$APP/LICENSE-plain.txt"
chmod +x "$APP/PinWidget" "$WIDGET_APPEX/PinWidgetExtension" \
  "$APP/PlugIns/PinTodayExtension.appex/PinTodayExtension"
# App Group ad-hoc 签进主 App 与全部扩展，签完回读校验（老规矩）
ENT=/tmp/pinwidget-group.entitlements
cat > "$ENT" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.security.application-groups</key>
	<array>
		<string>group.com.donk.pinwidget</string>
	</array>
</dict>
</plist>
EOF
for appex in "$APP"/PlugIns/*.appex; do
  codesign --force --sign - --entitlements "$ENT" "$appex"
done
codesign --force --sign - --entitlements "$ENT" "$APP"
codesign -d --entitlements :- "$APP" 2>/dev/null | grep -q group.com.donk.pinwidget
codesign -d --entitlements :- "$WIDGET_APPEX" 2>/dev/null | grep -q group.com.donk.pinwidget
echo "App Group entitlements embedded (app + all appex)"
rm -f PinWidget.ipa
zip -qr PinWidget.ipa Payload
ls -lh PinWidget.ipa
