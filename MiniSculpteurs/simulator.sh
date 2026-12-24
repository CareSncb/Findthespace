set -eo pipefail
mkdir -p screens
xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath DD CODE_SIGNING_ALLOWED=NO build | tail -40
for family in iPhone iPad; do
  id=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; print(next(d["udid"] for r,g in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in r for d in g if d["name"].startswith(sys.argv[1])))' "$family")
  xcrun simctl bootstatus "$id" -b
  xcrun simctl install "$id" DD/Build/Products/Debug-iphonesimulator/App.app
  xcrun simctl launch "$id" "$(node -p "require('./capacitor.config.json').appId")"
  sleep 10
  xcrun simctl io "$id" screenshot "screens/$family.png"
  xcrun simctl shutdown "$id"
done
