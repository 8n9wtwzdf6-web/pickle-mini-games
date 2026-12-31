set -e
lune run build.luau
lune run scene.luau
lune run meshcheck.luau
lune run smoke.luau
luau tests.luau
lune run artcheck.luau
