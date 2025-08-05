#!/bin/bash

# 步骤2：安装 Node.js（如果需要）

echo "🚀 步骤2：安装 Node.js"
echo "====================="

if command -v node >/dev/null 2>&1; then
    echo "✅ Node.js 已存在，跳过安装"
else
    echo "📦 安装 Node.js..."
    apt update -qq
    apt install -y nodejs npm
    
    if command -v node >/dev/null 2>&1; then
        echo "✅ Node.js 安装成功: $(node --version)"
    else
        echo "❌ Node.js 安装失败"
        exit 1
    fi
fi

echo "🎯 下一步：运行 ./step3-app.sh"