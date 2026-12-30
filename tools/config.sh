#!/bin/bash

SRC_DIRS=(
    "boot/splash/BootScreen"
    "core"
    "daemon"
    "fm"
    "libcoreui"
    "posic"
    "server/asyncjobprog"
    "server/itframework"
)

DEST_DIR="buildpkg"
SPCASE_BUILD_DIR="buildpkg_spcase"

for dir in "${SRC_DIRS[@]}"; do
   # 这个仓库里只有一部分目录（core、fm、boot/splash/BootScreen 等），daemon、libcoreui、
   # posic、server/* 要在装配后的树里才有。cp 失败时什么也不说，打出来的包就会少东西，
   # 所以缺哪个目录要说出名字。
   if [ ! -e "$dir" ]; then
      echo "警告: 缺少目录 $dir，包里不会有它"
      continue
   fi
   cp -rL "$dir" "$DEST_DIR"
done

SRC_OTHER_DIRS=(
    "core32/"
    "shell/bc/*"
    "shell/cc/*"
    "windows/*"
    "lib/*"
)

# 第二组目录也要进 buildpkg：原来这里把 DEST_O_DIR 赋给了它自己，变量一直是空的，
# 每一次 cp 都失败，shell/bc、shell/cc、windows 和 lib 从来没有进过包，而脚本
# 既不报错也不停止。赋值改成真正的目标目录，复制失败时说出来并退出。
DEST_O_DIR="$DEST_DIR"

rsync -av --relative "${SRC_OTHER_DIRS[0]}" "$SPCASE_BUILD_DIR"

for dir in "${SRC_OTHER_DIRS[@]:1}"; do
    # 数组里存的是通配符（shell/bc/*），加了引号传给 cp 就是字面量，cp 永远找不到它。
    # 先让 shell 展开，再逐个复制。
    for f in $dir; do
        cp -r "$f" "$DEST_O_DIR" || { echo "错误: 复制失败 $f"; exit 1; }
    done
done

ls buildpkg/
ls buildpkg_spcase/

mkdir pkg_out/

# Build core32
cd buildpkg_spcase/ &&
mv core32 lingmo-workspace/ &&
tar -Jcvf lingmo-workspace_3.0.5.orig.tar.xz --exclude='debian/' lingmo-workspace/ &&
(cd lingmo-workspace/ && apt build-dep ./ -y && dpkg-buildpackage -j10) &&
cp *.deb *.changes *.buildinfo *.dsc *.xz ../pkg_out
