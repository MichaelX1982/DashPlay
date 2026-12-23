#!/bin/bash
set -e

HOST="${1:-root@192.168.1.236}"
DIR="$(cd "$(dirname "$0")" && pwd)"
FILES=("phone-presence.py" "settings_page.py")

for f in "${FILES[@]}"; do
    if [ ! -f "$DIR/$f" ]; then
        echo "错误: 找不到本地文件 $DIR/$f，请确认 2 个新文件都放在同一目录下。"
        exit 1
    fi
done

echo "=== 目标盒子: $HOST ==="
echo "=== 1. 在盒子上安全备份原文件 (*.bak) ==="
ssh -o StrictHostKeyChecking=accept-new "$HOST" 'cd /opt/dashplay && cp -n phone-presence.py phone-presence.py.bak && cp -n settings_page.py settings_page.py.bak'

echo "=== 2. 通过 SCP 上传 2 个新文件到 /opt/dashplay/ ==="
scp -o StrictHostKeyChecking=accept-new "$DIR/phone-presence.py" "$DIR/settings_page.py" "$HOST:/opt/dashplay/"

echo "=== 3. 重启 DashPlay 服务使修改生效 ==="
ssh -o StrictHostKeyChecking=accept-new "$HOST" 'systemctl restart dashplay'

echo ""
echo "部署完成！如果以后需要一键回滚，执行："
echo "ssh $HOST 'cd /opt/dashplay && cp phone-presence.py.bak phone-presence.py && cp settings_page.py.bak settings_page.py && systemctl restart dashplay'"
