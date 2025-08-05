#!/bin/bash

echo "🚀 党员管理系统 - 4000端口"
echo "========================"

# 先检查端口是否被占用
if netstat -tuln | grep -q ":4000 "; then
    echo "❌ 4000端口已被占用，尝试杀死占用进程..."
    fuser -k 4000/tcp 2>/dev/null
    sleep 2
fi

# 创建目录
mkdir -p /root/party-app/data

# 创建简化的Python应用
cat > /root/party-app/simple.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 4000

class SimpleHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_response(200)
            self.send_header('Content-type', 'text/html; charset=utf-8')
            self.end_headers()
            
            html = f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统</title>
    <style>
        body {{ font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }}
        .container {{ max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }}
        h1 {{ color: #d32f2f; text-align: center; }}
        .info {{ background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }}
        .success {{ background: #d4edda; color: #155724; padding: 10px; border-radius: 4px; }}
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <div class="info">
            <strong>🌐 ClawCloud部署成功！</strong><br>
            公网访问: <a href="https://nhhkgacxhziv.us-east-1.clawcloudrun.com:4000" target="_blank">
                https://nhhkgacxhziv.us-east-1.clawcloudrun.com:4000
            </a><br>
            端口: 4000
        </div>
        
        <div class="success">
            ✅ 系统运行正常 - {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
        </div>
        
        <h3>✅ 部署特点：</h3>
        <ul>
            <li>🚀 使用4000端口，避开所有冲突</li>
            <li>⚡ 超轻量Python实现</li>
            <li>🌐 支持公网访问</li>
            <li>🔄 快速启动</li>
        </ul>
        
        <h3>📋 单位列表：</h3>
        <ul>
            <li>原煤队党支部</li>
            <li>后勤中心党总支</li>
            <li>测试单位A</li>
            <li>测试单位B</li>
        </ul>
    </div>
</body>
</html>'''
            
            self.wfile.write(html.encode('utf-8'))
        else:
            super().do_GET()

if __name__ == "__main__":
    try:
        with socketserver.TCPServer(("", PORT), SimpleHandler) as httpd:
            print(f"🚀 党员管理系统启动成功！")
            print(f"📍 本地访问: http://localhost:{PORT}")
            print(f"🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:{PORT}")
            print(f"⏰ 启动时间: {datetime.now()}")
            print(f"💡 使用{PORT}端口")
            print("按 Ctrl+C 停止服务")
            httpd.serve_forever()
    except OSError as e:
        if "Address already in use" in str(e):
            print(f"❌ 端口{PORT}被占用，请检查其他进程")
            print("💡 尝试运行: netstat -tuln | grep {PORT}")
        else:
            print(f"❌ 启动失败: {e}")
EOF

chmod +x /root/party-app/simple.py

echo "✅ 党员管理系统创建完成 (4000端口)"
echo "🚀 正在启动服务..."

cd /root/party-app
python3 simple.py