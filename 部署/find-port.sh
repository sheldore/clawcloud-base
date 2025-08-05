#!/bin/bash

echo "🔍 检查端口占用情况"
echo "==================="

# 检查常用端口
ports=(3000 3001 4000 4001 6000 7000 9000 9001)

for port in "${ports[@]}"; do
    if netstat -tuln | grep -q ":$port "; then
        echo "❌ 端口 $port 已被占用"
    else
        echo "✅ 端口 $port 可用"
    fi
done

echo ""
echo "🔍 当前所有监听端口："
netstat -tuln | grep LISTEN

echo ""
echo "💡 建议使用第一个可用端口"