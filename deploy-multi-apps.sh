#!/bin/bash

echo "🚀 部署多应用容器环境"
echo "======================"

# 构建镜像
echo "📦 构建 Docker 镜像..."
docker build -t clawcloud-multi-apps .

# 运行容器
echo "🚀 启动容器..."
docker run -d \
  --name clawcloud-apps \
  -p 3000:3000 \
  -p 5000:5000 \
  -p 8888:8888 \
  -p 9000:9000 \
  -v $(pwd)/data:/root/data \
  clawcloud-multi-apps

echo "✅ 部署完成！"
echo ""
echo "🌐 访问地址："
echo "  - 应用管理中心: http://localhost:9000"
echo "  - 党员管理系统: http://localhost:3000"
echo "  - WebSSH 终端: http://localhost:8888"
echo "  - 文件管理: http://localhost:5000"