#!/bin/bash

# 步骤1：基础环境准备（快速完成）

echo "🚀 步骤1：基础环境准备"
echo "========================"

# 创建目录
mkdir -p /root/apps/party-system/{public,data,uploads}
mkdir -p /root/logs

echo "✅ 目录创建完成"

# 检查 Node.js
if command -v node >/dev/null 2>&1; then
    echo "✅ Node.js 已存在: $(node --version)"
else
    echo "📦 需要安装 Node.js，请运行 step2-nodejs.sh"
fi

echo "🎯 下一步：运行 ./step2-nodejs.sh"