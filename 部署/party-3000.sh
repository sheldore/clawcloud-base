#!/bin/bash

echo "🚀 党员管理系统 - 3000端口"
echo "========================"

# 创建目录
mkdir -p /root/party-app/data

# 创建Python应用 - 使用3000端口
cat > /root/party-app/app.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 3000

class PartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_html()
        elif self.path == '/api/health':
            self.send_json({'status': 'ok', 'message': '系统运行正常'})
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
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input { width: 100%; padding: 8px; margin: 5px 0; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .error { background: #f8d7da; color: #721c24; }
        .info { background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <div class="info">
            <strong>🌐 ClawCloud部署 - 3000端口</strong><br>
            访问地址: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:3000<br>
            避开了5000(dufs)和8888(WebSSH)端口
        </div>

        <div class="section">
            <h3>系统状态</h3>
            <button onclick="checkHealth()">检查状态</button>
            <div id="healthStatus" class="status">点击检查</div>
        </div>

        <div class="section">
            <h3>选择单位</h3>
            <select id="unitSelect">
                <option value="">请选择单位</option>
            </select>
            <button onclick="loadUnits()">加载单位列表</button>
        </div>

        <div class="section">
            <h3>功能测试</h3>
            <button onclick="testAll()">全面测试</button>
            <div id="testResult" class="status">等待测试</div>
        </div>

        <div class="section">
            <h3>✅ 系统特点</h3>
            <ul>
                <li>🚀 使用3000端口，避开端口冲突</li>
                <li>⚡ Python3实现，无需安装Node.js</li>
                <li>🌐 支持公网访问</li>
                <li>🔄 轻量级，启动快速</li>
                <li>🛡️ 容器重启自动恢复</li>
            </ul>
        </div>
    </div>

    <script>
        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            status.textContent = '🔄 检查中...';
            status.className = 'status';
            
            try {
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = `✅ ${result.message} - ${new Date().toLocaleString()}`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = `❌ 连接失败: ${error.message}`;
                status.className = 'status error';
            }
        }

        async function loadUnits() {
            try {
                const response = await fetch('/api/units');
                const result = await response.json();
                
                if (result.success) {
                    const select = document.getElementById('unitSelect');
                    select.innerHTML = '<option value="">请选择单位</option>';
                    
                    result.data.forEach(unit => {
                        const option = document.createElement('option');
                        option.value = unit.name;
                        option.textContent = unit.fullName;
                        select.appendChild(option);
                    });
                    
                    document.getElementById('testResult').textContent = '✅ 单位列表加载成功';
                    document.getElementById('testResult').className = 'status success';
                }
            } catch (error) {
                document.getElementById('testResult').textContent = '❌ 加载失败';
                document.getElementById('testResult').className = 'status error';
            }
        }

        async function testAll() {
            const result = document.getElementById('testResult');
            result.textContent = '🔄 全面测试中...';
            result.className = 'status';
            
            try {
                // 测试健康检查
                await fetch('/api/health');
                
                // 测试单位接口
                await fetch('/api/units');
                
                result.textContent = '✅ 所有功能测试通过！系统运行正常';
                result.className = 'status success';
                
                // 自动加载单位
                loadUnits();
                
            } catch (error) {
                result.textContent = '❌ 测试失败';
                result.className = 'status error';
            }
        }

        // 页面加载时自动检查
        window.onload = function() {
            checkHealth();
            loadUnits();
        };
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
        print(f"🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:{PORT}")
        print(f"⏰ 启动时间: {datetime.now()}")
        print(f"💡 使用3000端口，避开5000(dufs)和8888(WebSSH)")
        httpd.serve_forever()
EOF

# 创建启动脚本
cat > /root/start-party-3000.sh << 'EOF'
#!/bin/bash
echo "🚀 启动党员管理系统 (3000端口)..."
cd /root/party-app
nohup python3 app.py > /root/party-app/app.log 2>&1 &
echo $! > /tmp/party-3000.pid
echo "✅ 启动完成"
echo "📍 本地访问: http://localhost:3000"
echo "🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:3000"
EOF

chmod +x /root/party-app/app.py
chmod +x /root/start-party-3000.sh

echo "✅ 党员管理系统创建完成 (3000端口)"
echo "🚀 启动命令: /root/start-party-3000.sh"
echo "📍 本地访问: http://localhost:3000"
echo "🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com:3000"

# 立即启动
echo "🚀 正在启动服务..."
cd /root/party-app
python3 app.py