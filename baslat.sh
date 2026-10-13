#!/usr/bin/env bash
# Lonca'yı yerelde çalıştırır: Firebase emülatörleri + Chrome'da uygulama.
# Kullanım (Git Bash):  ./baslat.sh
cd "$(dirname "$0")"
~/firebase-cli/firebase.exe emulators:start --only auth,firestore --project demo-lonca &
sleep 8
flutter run -d chrome
