#!/bin/bash

echo "🌐 ClawCloud 多应用环境部署"
echo "============================"

# 检查是否在 ClawCloud 环境中
if [ ! -d "/root" ]; then
    echo "❌ 请在 ClawCloud 环境中运行此脚本"
    exit 1
fi

echo "📦 准备部署环境..."

# 创建必要的目录
mkdir -p /root/logs
mkdir -p /root/apps  
mkdir -p /root/data
mkdir -p /root/supervisord

# 复制配置文件
cp club/configs/supervisord.conf /root/supervisord/

# 复制应用文件
cp club/entrypoint.sh /root/
chmod +x /root/entrypoint.sh

# 安装 Python 依赖
echo "📦 安装 Python 依赖..."
pip3 install webssh supervisor requests flask

# 安装 uv
echo "📦 安装 uv 包管理器..."
curl -LsSf https://astral.sh/uv/install.sh | sh
export PATH="$HOME/.cargo/bin:$PATH"
echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> /root/.bashrc

# 创建应用文件
echo "🚀 创建应用文件..."

# 创建党员管理系统
cat > /root/apps/party-system.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
import os
from datetime import datetime

PORT = 3000
DATA_DIR = '/root/data/party'

class PartySystemHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/' or self.path == '/party':
            self.send_party_page()
        elif self.path == '/api/health':
            self.send_json({
                'status': 'ok',
                'message': '党员管理系统运行正常',
                'timestamp': datetime.now().isoformat()
            })
        elif self.path == '/api/units':
            units = [
                {'name': '原煤队党支部', 'fullName': '原煤队党支部'},
                {'name': '后勤中心党总支', 'fullName': '后勤中心党总支'},
                {'name': '测试单位A', 'fullName': '测试单位A'},
                {'name': '测试单位B', 'fullName': '测试单位B'}
            ]
            self.send_json({'success': True, 'data': units})
        else:
            super().do_GET()
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_party_page(self):
        html = '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #d32f2f; text-align: center; }
        .info { background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        
        <div class="info">
            <strong>🌐 ClawCloud 多应用环境</strong><br>
            党员管理系统已成功部署并运行
        </div>

        <div class="section">
            <h3>系统状态</h3>
            <button onclick="checkHealth()">检查状态</button>
            <div id="healthStatus" class="status">点击检查</div>
        </div>

        <div class="section">
            <h3>快速导航</h3>
            <button onclick="window.open(':9000', '_blank')">📊 管理中心</button>
            <button onclick="window.open(':8888', '_blank')">💻 WebSSH</button>
            <button onclick="window.open(':5000', '_blank')">📁 文件管理</button>
        </div>
    </div>

    <script>
        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            status.textContent = '🔄 检查中...';
            
            try {
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = `✅ ${result.message}`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = `❌ 连接失败`;
                status.className = 'status error';
            }
        }

        window.onload = checkHealth;
    </script>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))

if __name__ == "__main__":
    os.makedirs(DATA_DIR, exist_ok=True)
    print(f"🚀 启动党员管理系统 - 端口 {PORT}")
    
    try:
        with socketserver.TCPServer(("", PORT), PartySystemHandler) as httpd:
            httpd.serve_forever()
    except Exception as e:
        print(f"❌ 启动失败: {e}")
EOF

# 创建应用管理中心
cat > /root/apps/app-manager.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 9000

class AppManagerHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/' or self.path == '/index.html':
            self.send_dashboard()
        else:
            super().do_GET()
    
    def send_dashboard(self):
        html = '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>ClawCloud 应用管理中心</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 0; background: #f5f5f5; }
        .header { background: #2c3e50; color: white; padding: 20px; text-align: center; }
        .container { max-width: 1000px; margin: 20px auto; padding: 0 20px; }
        .apps-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 20px; }
        .app-card { background: white; border-radius: 8px; padding: 20px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        .app-title { font-size: 18px; font-weight: bold; margin-bottom: 10px; color: #2c3e50; }
        .app-link { display: inline-block; margin: 10px 10px 0 0; padding: 8px 16px; background: #007bff; color: white; text-decoration: none; border-radius: 4px; }
    </style>
</head>
<body>
    <div class="header">
        <h1>🌐 ClawCloud 应用管理中心</h1>
        <p>多应用统一管理平台</p>
    </div>
    
    <div class="container">
        <div class="apps-grid">
            <div class="app-card">
                <div class="app-title">🏛️ 党员管理系统</div>
                <p>完整的党员信息管理系统</p>
                <a href=":3000" class="app-link" target="_blank">访问应用</a>
            </div>
            
            <div class="app-card">
                <div class="app-title">🌐 WebSSH 终端</div>
                <p>网页版SSH终端</p>
                <a href=":8888" class="app-link" target="_blank">访问终端</a>
            </div>
            
            <div class="app-card">
                <div class="app-title">📁 文件管理</div>
                <p>DUFS文件上传下载</p>
                <a href=":5000" class="app-link" target="_blank">访问文件</a>
            </div>
        </div>
    </div>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))

if __name__ == "__main__":
    print(f"🚀 启动应用管理中心 - 端口 {PORT}")
    
    try:
        with socketserver.TCPServer(("", PORT), AppManagerHandler) as httpd:
            httpd.serve_forever()
    except Exception as e:
        print(f"❌ 启动失败: {e}")
EOF

# 设置执行权限
chmod +x /root/apps/*.py

echo "🚀 启动 Supervisord 管理所有服务..."

# 启动 supervisord
/usr/bin/supervisord -n -c /root/supervisord/supervisord.conf &

echo ""
echo "🎉 ClawCloud 多应用环境部署完成！"
echo "=================================="
echo ""
echo "🌐 访问地址："
echo "  - 应用管理中心: :9000"
echo "  - 党员管理系统: :3000"  
echo "  - WebSSH 终端: :8888"
echo "  - 文件管理: :5000"
echo ""
echo "📊 查看服务状态: supervisorctl status"
echo "📝 查看日志: tail -f /root/logs/*.log"