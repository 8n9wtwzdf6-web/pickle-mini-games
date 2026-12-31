set -eu
cat Cast.py Studio.py > generate$1.py
blender -b -t 8 --python-exit-code 1 -P generate$1.py -- "$1" > /tmp/cast"$1".log 2>&1
tail -9 /tmp/cast"$1".log | cut -c1-150
