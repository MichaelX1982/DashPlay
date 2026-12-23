#!/bin/bash
set -e

# ================= 1. 配置参数（请核对后运行） =================
N1="192.168.1.236"
BUNDLE="/Users/I319527/Downloads/dashplay-bundle-2026.11.13.tar"
WORK="/tmp/dashplay-upgrade-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$WORK/upgrader"

echo "=== [准备] 清理可能冲突的 SSH 指纹 ==="
ssh-keygen -R "$N1" 2>/dev/null || true

# ================= 2. 远程全量备份到本地 =================
echo "=== [步骤 1] 正在备份盒子上的 /opt/dashplay 到本机 $WORK ==="
umask 077
ssh -o StrictHostKeyChecking=accept-new root@"$N1" 'tar -czf - -C /opt dashplay' > "$WORK/dashplay-before-upgrade.tar.gz"

# 校验压缩包完整且非空
gzip -t "$WORK/dashplay-before-upgrade.tar.gz"
tar -tzf "$WORK/dashplay-before-upgrade.tar.gz" > "$WORK/backup-files.txt"

if ! grep -q "dashplay/identity/" "$WORK/backup-files.txt"; then
    echo "❌ 错误：备份清单中未找到 identity 目录，已终止升级！"
    exit 1
fi
echo "✅ 备份成功并校验通过！备份保存在: $WORK"

# ================= 3. 提取 upgrade.py 并上传 =================
echo "=== [步骤 2] 提取 upgrade.py 并上传升级包到盒子 /tmp ==="
python3 -c "import tarfile,sys,pathlib; t=tarfile.open(sys.argv[1]); m=next(x for x in t.getmembers() if x.name.removeprefix('./')=='firmware/upgrade.py' and x.isfile()); pathlib.Path(sys.argv[2]).write_bytes(t.extractfile(m).read())" "$BUNDLE" "$WORK/upgrader/upgrade.py"

LOCAL_SHA=$(shasum -a 256 "$BUNDLE" | awk '{print $1}')
echo "本地包 SHA256: $LOCAL_SHA"

scp "$BUNDLE" root@"$N1":/tmp/dashplay-bundle.tar
scp "$WORK/upgrader/upgrade.py" root@"$N1":/tmp/upgrade.py

REMOTE_SHA=$(ssh root@"$N1" 'sha256sum /tmp/dashplay-bundle.tar' | awk '{print $1}')
echo "远端包 SHA256: $REMOTE_SHA"

if [ "$LOCAL_SHA" != "$REMOTE_SHA" ]; then
    echo "❌ 错误：传输后 SHA256 不一致（可能是 /tmp 空间不足），已终止！"
    exit 1
fi
echo "✅ 文件上传且 SHA256 校验完全一致！"

# ================= 4. Dry-Run 预演检查 =================
echo "=== [步骤 3] 执行 --dry-run 安全预演 ==="
DRY_OUT=$(ssh root@"$N1" 'python3 /tmp/upgrade.py /tmp/dashplay-bundle.tar --dry-run')
echo "$DRY_OUT"

if echo "$DRY_OUT" | grep -E "state/|identity/|service\.json"; then
    echo "❌ 危险：dry-run 检测到会修改 state/identity/service.json，已终止升级！"
    exit 1
fi
echo "✅ dry-run 检查安全，不会覆盖配置与证书！"

# ================= 5. 正式触发后台升级 =================
echo "=== [步骤 4] 触发 systemd 独立后台升级 ==="
echo "⚠️  注意：接下来 1~2 分钟盒子 WiFi 会重启断开，请勿断电！"
ssh root@"$N1" 'systemd-run --unit=dashplay-upgrade --collect python3 /tmp/upgrade.py /tmp/dashplay-bundle.tar'

echo "🚀 升级指令已下发！请等待约 90~120 秒后查看结果。"
