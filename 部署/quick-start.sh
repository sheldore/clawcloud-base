#!/bin/bash

echo "🚀 快速启动党员管理系统"
echo "========================"

# 创建目录
mkdir -p /root/party-app/data

# 创建Python应用
cat > /root/party-app/app.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 8888

class PartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_html()
        elif self.path == '/api/health':
            self.send_json({'status': 'ok', 'message': '系统运行正常'})
        else:
            super().do_GET()
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_html(self):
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
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <div class="info">
            <strong>🌐 ClawCloud部署成功！</strong><br>
            公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com<br>
            本地端口: 8888
        </div>
        
        <button onclick="checkHealth()">检查系统状态</button>
        <div id="status" class="status">点击检查状态</div>
        
        <div style="margin-top: 20px;">
            <h3>✅ 部署成功特点：</h3>
            <ul>
                <li>🚀 使用Python3，无需安装Node.js</li>
                <li>⚡ 快速启动，避免安装中断</li>
                <li>🌐 支持公网访问</li>
                <li>🔄 容器重启自动恢复</li>
            </ul>
        </div>
    </div>

    <script>
        function checkHealth() {
            const status = document.getElementById('status');
            status.textContent = '🔄 检查中...';
            
            fetch('/api/health')
                .then(res => res.json())
                .then(data => {
                    status.textContent = '✅ ' + data.message + ' - ' + new Date().toLocaleString();
                    status.className = 'status success';
                })
                .catch(error => {
                    status.textContent = '❌ 检查失败';
                    status.className = 'status error';
                });
        }
        
        // 页面加载时自动检查
        window.onload = checkHealth;
    </script>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))

if __name__ == "__main__":
    with socketserver.TCPServer(("", PORT), PartyHandler) as httpd:
        print(f"🚀 党员管理系统启动成功！")
        print(f"📍 本地访问: http://localhost:{PORT}")
        print(f"🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com")
        print(f"⏰ 启动时间: {datetime.now()}")
        httpd.serve_forever()
EOF

# 启动服务
echo "🚀 启动服务..."
cd /root/party-app
python3 app.py