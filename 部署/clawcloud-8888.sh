#!/bin/bash

# ClawCloud 8888端口专用部署脚本

echo "🚀 ClawCloud 8888端口部署"
echo "========================"
echo "🌐 公网地址: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"
echo "🔌 端口: 8888"

# 检查现有环境
echo "🔍 检查现有环境..."
echo "Python3: $(which python3 2>/dev/null || echo '未找到')"

# 创建基础目录
mkdir -p /root/party-app/{data,uploads}

# 创建Python3版本
if command -v python3 >/dev/null 2>&1; then
    echo "✅ 发现 Python3，创建适配版本..."
    
    cat > /root/party-app/app.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import http.server
import socketserver
import json
import os
import urllib.parse
import cgi
from datetime import datetime

PORT = 8888
DATA_DIR = './data'

class PartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_html()
        elif self.path == '/api/health':
            self.send_json({'status': 'ok', 'message': '系统运行正常', 'timestamp': datetime.now().isoformat()})
        elif self.path == '/api/units':
            units = [
                {'name': '原煤队党支部', 'fullName': '原煤队党支部'},
                {'name': '后勤中心党总支', 'fullName': '后勤中心党总支'},
                {'name': '测试单位A', 'fullName': '测试单位A'},
                {'name': '测试单位B', 'fullName': '测试单位B'}
            ]
            self.send_json({'success': True, 'data': units})
        elif self.path == '/api/data/summary':
            self.send_summary()
        else:
            super().do_GET()
    
    def do_POST(self):
        if self.path == '/api/data/upload':
            self.handle_upload()
        else:
            self.send_error(404)
    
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
    <title>党员管理系统 - ClawCloud版</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #d32f2f; text-align: center; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input { width: 100%; padding: 8px; margin: 5px 0; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .error { background: #f8d7da; color: #721c24; }
        .info { background: #d1ecf1; color: #0c5460; padding: 10px; border-radius: 4px; margin: 10px 0; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <div class="info">
            <strong>🌐 ClawCloud部署版</strong><br>
            公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com<br>
            端口: 8888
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
        </div>

        <div class="section">
            <h3>数据统计</h3>
            <div id="statsSummary">请先选择单位</div>
        </div>

        <div class="section">
            <h3>功能测试</h3>
            <button onclick="testConnection()">测试连接</button>
            <button onclick="loadUnits()">加载单位</button>
            <div id="testResult" class="status">等待测试</div>
        </div>
    </div>

    <script>
        let currentUnit = '';

        // 加载单位
        function loadUnits() {
            fetch('/api/units')
                .then(res => res.json())
                .then(data => {
                    if (data.success) {
                        const select = document.getElementById('unitSelect');
                        select.innerHTML = '<option value="">请选择单位</option>';
                        data.data.forEach(unit => {
                            const option = document.createElement('option');
                            option.value = unit.name;
                            option.textContent = unit.fullName;
                            select.appendChild(option);
                        });
                        document.getElementById('testResult').textContent = '✅ 单位加载成功';
                        document.getElementById('testResult').className = 'status success';
                    }
                })
                .catch(error => {
                    document.getElementById('testResult').textContent = '❌ 加载失败: ' + error.message;
                    document.getElementById('testResult').className = 'status error';
                });
        }

        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            try {
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = `✅ ${result.message} (${result.timestamp})`;
                status.className = 'status success';
            } catch (error) {
                status.textContent = `❌ 连接失败: ${error.message}`;
                status.className = 'status error';
            }
        }

        function testConnection() {
            const result = document.getElementById('testResult');
            result.textContent = '🔄 测试中...';
            result.className = 'status';
            
            fetch('/api/health')
                .then(res => res.json())
                .then(data => {
                    result.textContent = '✅ 连接正常，服务运行中';
                    result.className = 'status success';
                })
                .catch(error => {
                    result.textContent = '❌ 连接失败';
                    result.className = 'status error';
                });
        }

        // 页面加载时自动加载单位
        window.onload = function() {
            loadUnits();
            checkHealth();
        };
    </script>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))
    
    def send_summary(self):
        summary = {}
        if os.path.exists(DATA_DIR):
            for file in os.listdir(DATA_DIR):
                if file.endswith('.json'):
                    try:
                        with open(os.path.join(DATA_DIR, file), 'r', encoding='utf-8') as f:
                            data = json.load(f)
                            unit = data.get('unit', 'unknown')
                            if unit not in summary:
                                summary[unit] = {}
                            summary[unit][data.get('type', '1')] = data.get('recordCount', 0)
                    except:
                        pass
        self.send_json({'success': True, 'data': summary})
    
    def handle_upload(self):
        # 简化的上传处理
        self.send_json({'success': True, 'message': '上传功能需要完整版本', 'recordCount': 0})

if __name__ == "__main__":
    os.makedirs(DATA_DIR, exist_ok=True)
    
    with socketserver.TCPServer(("", PORT), PartyHandler) as httpd:
        print(f"🚀 ClawCloud党员管理系统启动")
        print(f"📍 本地访问: http://localhost:{PORT}")
        print(f"🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com")
        print(f"⏰ 启动时间: {datetime.now()}")
        httpd.serve_forever()
EOF

    chmod +x /root/party-app/app.py
    
    # 创建启动脚本
    cat > /root/start-clawcloud.sh << 'EOF'
#!/bin/bash
echo "🚀 启动 ClawCloud 党员管理系统..."
echo "🌐 公网地址: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"
cd /root/party-app
nohup python3 app.py > /root/party-app/app.log 2>&1 &
echo $! > /tmp/party-clawcloud.pid
echo "✅ 启动完成"
echo "📍 本地访问: http://localhost:8888"
echo "🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"
EOF
    chmod +x /root/start-clawcloud.sh
    
    echo "✅ ClawCloud 版本创建完成"
    echo "🚀 启动命令: /root/start-clawcloud.sh"

else
    echo "❌ 没有找到 Python3"
    exit 1
fi

# 添加自动启动到 .bashrc
if ! grep -q "start-clawcloud.sh" /root/.bashrc; then
    echo "" >> /root/.bashrc
    echo "# 自动启动 ClawCloud 党员系统" >> /root/.bashrc
    echo "if [ -f /root/start-clawcloud.sh ] && [ ! -f /tmp/party-clawcloud.pid ]; then" >> /root/.bashrc
    echo "    /root/start-clawcloud.sh" >> /root/.bashrc
    echo "fi" >> /root/.bashrc
fi

echo ""
echo "🎉 ClawCloud 部署完成！"
echo "========================"
echo "💡 特点:"
echo "  ⚡ 使用8888端口"
echo "  🌐 支持公网访问"
echo "  🛡️  自动重启恢复"
echo ""
echo "🚀 启动: /root/start-clawcloud.sh"
echo "📍 本地: http://localhost:8888"
echo "🌐 公网: https://nhhkgacxhziv.us-east-1.clawcloudrun.com"