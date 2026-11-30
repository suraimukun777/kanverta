#!/bin/zsh
# usage: capture.sh <sim id> <lang> <ads 0|1> <out dir>
set -e
SP=/private/tmp/claude-501/-Users-kugeraihikaru-----app2/eb980b2a-1b21-4021-8d65-c2cabffdf4d6/scratchpad
export DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer
ID=$1; LANG_=$2; ADS=$3; OUT=$4
xcrun simctl boot $ID 2>/dev/null || true
xcrun simctl status_bar $ID override --time "9:41" --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl privacy $ID grant location com.kanverta.app >/dev/null 2>&1 || true
R=$SP/cap-$$.xcresult; rm -rf $R
cd /Users/kugeraihikaru/アプリ/app2/Kanverta
TEST_RUNNER_KANVERTA_SCREENSHOTS=1 TEST_RUNNER_KANVERTA_LANG=$LANG_ TEST_RUNNER_KANVERTA_SHOW_ADS=$ADS xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination "platform=iOS Simulator,id=$ID" -only-testing:KanvertaUITests/ScreenshotUITests -resultBundlePath $R > $SP/cap.log 2>&1 || { grep -E "error" $SP/cap.log | tail -3; exit 1; }
rm -rf $OUT; mkdir -p $OUT
xcrun xcresulttool export attachments --path $R --output-path $OUT >/dev/null
cd $OUT && python3 -c "
import json,os
for t in json.load(open('manifest.json')):
  for a in t['attachments']:
    n=a.get('suggestedHumanReadableName','')
    if n.startswith('shot-'): os.rename(a['exportedFileName'], n.split('_')[0]+'.png')
    else: os.remove(a['exportedFileName'])
"
rm -f manifest.json; rm -rf $R
xcrun simctl shutdown $ID
echo "ok $OUT: $(ls)"
