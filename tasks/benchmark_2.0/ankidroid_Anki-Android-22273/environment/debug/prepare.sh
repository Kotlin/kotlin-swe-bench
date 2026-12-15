#!/bin/bash
set -e

cd /home/Anki-Android
git config core.autocrlf input
git config core.filemode false
echo ".gitattributes" >> .git/info/exclude
git add .
git reset --hard
bash /home/check_git_changes.sh
git checkout ffe1bbde24fbc994b66c3a83cb153722dfdcdd39
git clean -fd
bash /home/check_git_changes.sh
bash /home/seal_git_history.sh /home/Anki-Android

./gradlew clean jacocoUnitTestReport --continue --max-workers=4 || true
