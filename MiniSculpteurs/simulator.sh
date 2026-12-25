set -eo pipefail
mkdir -p screens
# Active le test OpenCascade dans la copie du simulateur uniquement.
sed -i '' 's|</head>|<meta name="test-cao"></head>|' ios/App/App/public/index.html
xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath DD CODE_SIGNING_ALLOWED=NO build | tail -40
for family in iPhone iPad; do
  id=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; print(next(d["udid"] for r,g in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in r for d in g if d["name"].startswith(sys.argv[1])))' "$family")
  xcrun simctl bootstatus "$id" -b
  xcrun simctl install "$id" DD/Build/Products/Debug-iphonesimulator/App.app
  xcrun simctl launch "$id" "$(node -p "require('./capacitor.config.json').appId")"
  sleep 10
  xcrun simctl io "$id" screenshot "screens/$family.png"
  container=$(xcrun simctl get_app_container "$id" "$(node -p "require('./capacitor.config.json').appId")" data)
  cat "$container/Library/Caches/mini-test.txt"
  grep -q '^OK' "$container/Library/Caches/mini-test.txt"
  for i in {1..50}; do
    test -s "$container/Library/Caches/mini-cad.txt" && break
    sleep 1
  done
  cat "$container/Library/Caches/mini-cad.txt"
  grep -q '^OK' "$container/Library/Caches/mini-cad.txt"
  xcrun simctl shutdown "$id"
done
