#!/bin/bash
set -xe

[ -d build ] || git clone https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools.git build

# Patch build-kernel.sh once: support space-separated defconfigs/fragments via merge_config.sh.
# sweet needs: vendor/sdmsteppe-perf_defconfig vendor/sweet.config vendor/halium.config
if ! grep -q "Halium port: merge_config" build/build-kernel.sh; then
python3 - <<'PY'
p='build/build-kernel.sh'
s=open(p).read()
old='''cd "$KERNEL_DIR"
make O="$OUT" $MAKEOPTS $deviceinfo_kernel_defconfig'''
new='''cd "$KERNEL_DIR"

# Halium port: merge_config support for space-separated defconfig + fragments
if echo "$deviceinfo_kernel_defconfig" | grep -q " "; then
    read -r -a cfgs <<< "$deviceinfo_kernel_defconfig"
    for c in "${cfgs[@]}"; do
        if [ ! -f "arch/$ARCH/configs/$c" ] && [ -f "$HERE/kernel/$(basename "$c")" ]; then
            mkdir -p "$(dirname "arch/$ARCH/configs/$c")"
            cp "$HERE/kernel/$(basename "$c")" "arch/$ARCH/configs/$c"
        fi
    done
    cfg_paths=()
    for c in "${cfgs[@]}"; do
        if [ -f "arch/$ARCH/configs/$c" ]; then
            cfg_paths+=("arch/$ARCH/configs/$c")
        elif [ -f "$c" ]; then
            cfg_paths+=("$c")
        else
            echo "ERROR: config fragment not found: $c" >&2
            exit 1
        fi
    done
    ./scripts/kconfig/merge_config.sh -O "$OUT" -m "${cfg_paths[@]}"
    make O="$OUT" $MAKEOPTS olddefconfig
else
    make O="$OUT" $MAKEOPTS $deviceinfo_kernel_defconfig
fi'''
if old not in s:
    raise SystemExit('patch anchor not found in build-kernel.sh')
open(p,'w').write(s.replace(old,new))
print('patched build-kernel.sh')
PY
fi

# Work around restricted PATH in build tools: host linker may be missing for 4.14 hostcc.
if ! grep -q "ld ld.lld lld" build/build.sh; then
python3 - <<'PY2'
p='build/build.sh'
s=open(p).read()
s=s.replace('ALLOWED_HOST_TOOLS="bash git perl sh sync tar yes"',
            'ALLOWED_HOST_TOOLS="bash git perl sh sync tar yes ld ld.lld lld"')
open(p,'w').write(s)
print('patched build.sh host tools')
PY2
fi

exec ./build/build.sh "$@"
