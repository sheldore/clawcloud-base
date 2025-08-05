#!/bin/bash

# 步骤3：创建应用文件

echo "🚀 步骤3：创建应用文件"
echo "====================="

cd /root/apps/party-system

# 创建 package.json
echo "📝 创建 package.json..."
cat > package.json << 'EOF'
{
  "name": "party-system-simple",
  "version": "1.0.0",
  "main": "server.js",
  "dependencies": {
    "express": "^4.18.2",
    "multer": "^1.4.5-lts.1",
    "xlsx": "^0.18.5",
    "cors": "^2.8.5"
  }
}
EOF

echo "✅ package.json 创建完成"
echo "🎯 下一步：运行 ./step4-install.sh"