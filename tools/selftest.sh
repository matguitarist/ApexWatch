#!/bin/zsh
# Runs the in-app self-test against a fresh store in /tmp. Exit code 0 when every check passed.
set -u
rm -rf ~/Library/Saved\ Application\ State/com.mathieuares.apexwatch.savedState
store=/tmp/ApexWatch-self.json
rm -f $store ${store:r}.log ${store:r}-health.*
APP_STORE=$store ~/Applications/ApexWatch.app/Contents/MacOS/ApexWatch --selftest
