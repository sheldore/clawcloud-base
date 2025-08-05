#!/bin/bash

# 通用部署脚本 - 自动检测公网地址
# 无需手动更新地址

echo "🚀 开始通用部署..."

# 自动检测当前公网地址
detect_public_url() {
    # 尝试从环境变量获取
    if [ ! -z "$PUBLIC_URL" ]; then
        echo "$PUBLIC_URL"
        return
    fi
    
    # 尝试从容器元数据获取（如果可用）
    local detected_url=""
    
    # 检查是否有预设的地址模式
    if curl -s http://localhost >/dev/null 2>&1; then
        detected_url="http://localhost"
    fi
    
    echo "$detected_url"
}

# 运行持久化部署
./persistent-deployment.sh

# 获取当前地址
CURRENT_URL=$(detect_public_url)

echo ""
echo "🌐 地址检测结果:"
echo "================================"
if [ ! -z "$CURRENT_URL" ]; then
    echo "📍 检测到地址: $CURRENT_URL"
else
    echo "📍 请手动确认访问地址"
fi

echo ""
echo "💡 提示:"
echo "  如果地址再次变化，只需运行:"
echo "  ./universal-deploy.sh"
echo ""
echo "✅ 通用部署完成！"