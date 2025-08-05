#!/bin/bash

# 一键执行所有步骤（如果不怕被中断）

echo "🚀 一键部署党员管理系统"
echo "========================"

chmod +x step*.sh

echo "执行步骤1..."
./step1-basic.sh

echo "执行步骤2..."
./step2-nodejs.sh

echo "执行步骤3..."
./step3-app.sh

echo "执行步骤4..."
./step4-install.sh

echo "执行步骤5..."
./step5-code.sh

echo "执行步骤6..."
./step6-frontend.sh

echo "执行步骤7..."
./step7-autostart.sh

echo "执行步骤8..."
./step8-start.sh

echo "🎉 一键部署完成！"