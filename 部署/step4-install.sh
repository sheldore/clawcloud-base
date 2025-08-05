#!/bin/bash

# 步骤4：安装依赖

echo "🚀 步骤4：安装依赖"
echo "=================="

cd /root/apps/party-system

echo "📦 安装 npm 依赖..."
npm install --production --no-optional --silent

if [ $? -eq 0 ]; then
    echo "✅ 依赖安装成功"
else
    echo "⚠️  依赖安装失败，但可以继续"
fi

echo "🎯 下一步：运行 ./step5-code.sh"