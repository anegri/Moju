set -eu
flutter create --empty --org com.anegri --project-name moju --platforms android,ios native
cp lib/*.dart native/lib/
mkdir -p native/test
cp test/*.dart native/test/
