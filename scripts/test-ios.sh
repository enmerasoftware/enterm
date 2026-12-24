#!/bin/zsh
# Runs the phone app's own tests on a simulator. Usage: scripts/test-ios.sh <simulator id>
set -e
root=${0:A:h:h}
cd "$root/enterm-ios"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodegen generate --spec project.yml >/dev/null
run() {
  xcodebuild -project EntermPhone.xcodeproj -scheme EntermPhoneTests -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath build -jobs 2 \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 60 \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= "$@"
}
simulator=$1
run build-for-testing
# On a simulator that never had the test store, Apple opens the purchase connection just before the test store is
# written down, and the first purchase asks for a real Apple account. One test that buys nothing puts the store in place.
run -only-testing:EntermPhoneTests/ProStoreTests/testPriceComesFromTheStore test-without-building
run test-without-building
