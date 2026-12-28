#!/bin/bash
set -e

TARGET_DIR="bin/targets/sunxi/cortexa53"

# 1. 兜底检查，确保脚本在 OpenWrt 根目录下执行
if [ ! -d "$TARGET_DIR" ]; then
    echo "Error: 找不到 $TARGET_DIR，请确认当前路径。"
    exit 1
fi

# 确保存放版本记录的目录存在
mkdir -p wget

# 2. 清理冗余文件
rm -f "$TARGET_DIR"/*.buildinfo
rm -f "$TARGET_DIR"/*.manifest
rm -f "$TARGET_DIR"/sha256sums
rm -f "$TARGET_DIR"/profiles.json
rm -f "$TARGET_DIR"/*-kernel.bin
rm -f "$TARGET_DIR"/*-rootfs.*
rm -f "$TARGET_DIR"/*.vmdk

# 3. 使用当前时间生成固件版本号
rename_version=$(date '+%y%m%d%H%M')

# 4. 动态解析内核大版本与补丁号
kernel_patchver=$(grep "KERNEL_PATCHVER:=" target/linux/sunxi/Makefile | cut -d '=' -f2 | tr -d ' ')
kernel_include_file="include/kernel-${kernel_patchver}"

if [ -f "$kernel_include_file" ]; then
    # 提取类似 LINUX_VERSION-6.6 = .32 中的补丁号
    kernel_subver=$(grep "^LINUX_VERSION-${kernel_patchver}" "$kernel_include_file" | awk -F'.' '{print $NF}' | tr -d ' ')
    [ -n "$kernel_subver" ] && ver=".${kernel_subver}" || ver=""
else
    ver=""
fi

# 5. 统一版本号；文件名明确区分根文件系统格式
pure_version="${rename_version}-${kernel_patchver}${ver}"
base_name="openwrt-sunxi-orangepi-zero3-${pure_version}"

# 6. 分别处理 SquashFS 和 EXT4 镜像
cd "$TARGET_DIR" || exit 1

squashfs_file=$(find . -maxdepth 1 -type f -name '*orangepi-zero3*squashfs*sdcard*.img.gz' -print -quit)
ext4_file=$(find . -maxdepth 1 -type f -name '*orangepi-zero3*ext4*sdcard*.img.gz' -print -quit)

found_image=false
: > openwrt_zero3.md5

if [ -n "$squashfs_file" ]; then
    squashfs_name="${base_name}-squashfs.img.gz"
    mv -f "$squashfs_file" "$squashfs_name"
    md5sum "$squashfs_name" >> openwrt_zero3.md5
    echo "Renamed SquashFS image: $squashfs_name"
    found_image=true
fi

if [ -n "$ext4_file" ]; then
    ext4_name="${base_name}-ext4.img.gz"
    mv -f "$ext4_file" "$ext4_name"
    md5sum "$ext4_name" >> openwrt_zero3.md5
    echo "Renamed EXT4 image: $ext4_name"
    found_image=true
fi

if [ "$found_image" != true ]; then
    echo "Error: 未找到 Orange Pi Zero 3 的 SquashFS 或 EXT4 SD 卡镜像。"
    exit 1
fi

# 7. 回到源码根目录，生成 GitHub Release 标签与文件清单
cd - >/dev/null

# 纯版本号供 GitHub Release tag 使用
echo "$pure_version" > wget/op_version1

# 记录目标目录中的最终文件名
ls -1 "$TARGET_DIR" > wget/open_dev_md5

exit 0
