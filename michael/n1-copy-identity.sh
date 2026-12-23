#!/bin/bash
# 把两个认证文件推到 N1 并落位
# 用法：bash /tmp/n1-copy-identity.sh
# 中间会提示两次密码：都输 1234

set -e
N1=192.168.1.236
SRC=/Users/I319527/Downloads/offline-mfi

echo "[0] 清理可能存在的旧 SSH 指纹记录"
ssh-keygen -R "$N1" 2>/dev/null || true


echo "[1] scp 传两个文件到 N1 /tmp/"
scp -o StrictHostKeyChecking=accept-new \
    "$SRC/identity.pk8" "$SRC/certificate.p7b" \
    root@"$N1":/tmp/

echo
echo "[2] ssh 到 N1：落位、改权限、重启服务、看日志"
ssh -o StrictHostKeyChecking=accept-new root@"$N1" bash -s <<'REMOTE'

set -e
mkdir -p /opt/dashplay/identity/offline-mfi
chmod 700 /opt/dashplay/identity/offline-mfi

mv -f /tmp/identity.pk8 /opt/dashplay/identity/offline-mfi
mv -f /tmp/certificate.p7b /opt/dashplay/identity/offline-mfi

chmod 600 /opt/dashplay/identity/offline-mfi/identity.pk8 /opt/dashplay/identity/offline-mfi/certificate.p7b

echo "--- files in place ---"
ls -la /opt/dashplay/identity/offline-mfi

echo "--- restart dashplay ---"
systemctl restart dashplay

sleep 3
echo "--- service status ---"
systemctl is-active dashplay
echo "--- last 20 lines of receiver log ---"
tail -20 /run/dashplay/receiver.log 2>/dev/null || tail -20 /var/run/dashplay/receiver.log 2>/dev/null || echo "(no receiver log yet)"

REMOTE

echo
echo "[DONE] 完成。回到 iPad 的 CarPlay 设置页，重新「添加 iPhone」或等待自动重连"
