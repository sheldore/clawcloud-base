#!/bin/bash

echo "🚀 启动服务并等待端口配置"
echo "=========================="

# 同时启动3000和4000端口的服务
echo "🔄 启动3000端口服务..."
mkdir -p /root/party-app-3000
cat > /root/party-app-3000/app.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 3000

class PartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_response(200)
            self.send_header('Content-type', 'text/html; charset=utf-8')
            self.end_headers()
            html = f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统 - 3000端口</title>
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
            <strong>🌐 3000端口服务运行中</strong><br>
            等待ClawCloud分配公网地址...<br>
            预期地址: https://vomnyrysymp.us-east-1.clawcloudrun.com
        </div>
        <div class="success">
            ✅ 服务运行正常 - {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
        </div>
        <h3>📋 党员单位：</h3>
        <ul>
            <li>✅ 原煤队党支部</li>
            <li>✅ 后勤中心党总支</li>
            <li>✅ 测试单位A</li>
            <li>✅ 测试单位B</li>
        </ul>
    </div>
</body>
</html>'''
            self.wfile.write(html.encode('utf-8'))
        else:
            super().do_GET()

if __name__ == "__main__":
    with socketserver.TCPServer(("", PORT), PartyHandler) as httpd:
        print(f"🚀 3000端口服务启动成功！")
        print(f"📍 本地访问: http://localhost:{PORT}")
        print(f"🌐 等待公网: https://vomnyrysymp.us-east-1.clawcloudrun.com")
        httpd.serve_forever()
EOF

# 后台启动3000端口服务
cd /root/party-app-3000
nohup python3 app.py > app.log 2>&1 &
echo $! > /tmp/party-3000.pid

echo "✅ 3000端口服务已启动"

# 启动4000端口服务
echo "🔄 启动4000端口服务..."
mkdir -p /root/party-app-4000
cat > /root/party-app-4000/app.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 4000

class PartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_response(200)
            self.send_header('Content-type', 'text/html; charset=utf-8')
            self.end_headers()
            html = f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统 - 4000端口</title>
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
            <strong>🌐 4000端口服务运行中</strong><br>
            等待ClawCloud分配公网地址...<br>
            预期地址: https://zamdlteqgvy.us-east-1.clawcloudrun.com
        </div>
        <div class="success">
            ✅ 服务运行正常 - {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
        </div>
        <h3>📋 党员单位：</h3>
        <ul>
            <li>✅ 原煤队党支部</li>
            <li>✅ 后勤中心党总支</li>
            <li>✅ 测试单位A</li>
            <li>✅ 测试单位B</li>
        </ul>
    </div>
</body>
</html>'''
            self.wfile.write(html.encode('utf-8'))
        else:
            super().do_GET()

if __name__ == "__main__":
    with socketserver.TCPServer(("", PORT), PartyHandler) as httpd:
        print(f"🚀 4000端口服务启动成功！")
        print(f"📍 本地访问: http://localhost:{PORT}")
        print(f"🌐 等待公网: https://zamdlteqgvy.us-east-1.clawcloudrun.com")
        httpd.serve_forever()
EOF

cd /root/party-app-4000
python3 app.py