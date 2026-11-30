#!/bin/zsh
# usage: capw.sh <sim> <lang> <out>
SP=/private/tmp/claude-501/-Users-kugeraihikaru-----app2/eb980b2a-1b21-4021-8d65-c2cabffdf4d6/scratchpad
export DEVELOPER_DIR=/Applications/Xcode-26.3.app/Contents/Developer
ID=$1; L=$2; OUT=$3
xcrun simctl boot $ID 2>/dev/null; xcrun simctl bootstatus $ID -b >/dev/null 2>&1
R=$SP/capw-$$.xcresult; rm -rf $R
cd /Users/kugeraihikaru/アプリ/app2/Kanverta
TEST_RUNNER_KANVERTA_SCREENSHOTS=1 TEST_RUNNER_KANVERTA_LANG=$L xcodebuild test -project Kanverta.xcodeproj -scheme Kanverta -sdk iphonesimulator -destination "platform=iOS Simulator,id=$ID" -only-testing:KanvertaUITests/ScreenshotUITests/testCaptureWidgets -resultBundlePath $R > $SP/capw.log 2>&1 || grep -E "error:" $SP/capw.log | tail -2
rm -rf $OUT; mkdir -p $OUT; xcrun xcresulttool export attachments --path $R --output-path $OUT >/dev/null
cd $OUT && python3 -c "
import json,os
for t in json.load(open('manifest.json')):
  for a in t['attachments']:
    n=a.get('suggestedHumanReadableName','')
    if n.startswith('shot-widget'): os.rename(a['exportedFileName'], n.split('_')[0]+'.png')
    else: os.remove(a['exportedFileName'])
"; rm -f manifest.json; rm -rf $R; xcrun simctl shutdown $ID; echo "ok $OUT: $(ls | tr '\n' ' ')"
