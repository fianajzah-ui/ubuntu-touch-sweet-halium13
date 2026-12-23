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

# Patch make-bootimage.sh: header v2 fails when DTB is empty; make dtb arg conditional.
if ! grep -q "Halium port: dtb optional" build/make-bootimage.sh; then
python3 - <<'PY3'
p='build/make-bootimage.sh'
s=open(p).read()
old='''if [ "$deviceinfo_bootimg_header_version" -eq 2 ]; then
    EXTRA_ARGS+=" --dtb $DTB --dtb_offset $deviceinfo_flash_offset_dtb"
fi'''
new='''if [ "$deviceinfo_bootimg_header_version" -eq 2 ]; then
    # Halium port: dtb optional guard (avoid empty --dtb arg)
    if [ -z "$DTB" ]; then
        # sweet: MUST use xiaomi-sdmmagpie.dtb (overlay base), NEVER generic sdmmagpie.dtb
        DTB="$(find "$KERNEL_OBJ/arch/$ARCH/boot/dts/qcom" -maxdepth 1 -name 'xiaomi-sdmmagpie.dtb' 2>/dev/null | head -1)"
        if [ -z "$DTB" ]; then
            echo "ERROR: xiaomi-sdmmagpie.dtb not found (refusing generic sdmmagpie.dtb)" >&2
            find "$KERNEL_OBJ/arch/$ARCH/boot/dts/qcom" -maxdepth 1 -name '*.dtb' 2>/dev/null | sort >&2 || true
            exit 1
        fi
    fi
    if [ -n "$DTB" ]; then
        EXTRA_ARGS+=" --dtb $DTB --dtb_offset $deviceinfo_flash_offset_dtb"
    fi
fi'''
if old in s:
    s=s.replace(old,new)
old2='''    if [ "$deviceinfo_bootimg_header_version" -ge 2 ]; then
        EXTRA_ARGS+=" --header_version 2 --dtb $DTB --dtb_offset $deviceinfo_flash_offset_dtb"
    fi'''
new2='''    if [ "$deviceinfo_bootimg_header_version" -ge 2 ]; then
        if [ -n "$DTB" ]; then
            EXTRA_ARGS+=" --header_version 2 --dtb $DTB --dtb_offset $deviceinfo_flash_offset_dtb"
        else
            EXTRA_ARGS+=" --header_version 2"
        fi
    fi'''
if old2 in s:
    s=s.replace(old2,new2)
open(p,'w').write(s)
print('patched make-bootimage.sh')
PY3
fi

exec ./build/build.sh "$@"
