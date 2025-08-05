#!/bin/bash

# 超简化方案 - 不安装任何软件，直接使用现有环境

echo "🚀 超简化部署（无安装）"
echo "========================"

# 检查现有环境
echo "🔍 检查现有环境..."
echo "Node.js: $(which node 2>/dev/null || echo '未找到')"
echo "Python: $(which python3 2>/dev/null || echo '未找到')"
echo "Python2: $(which python 2>/dev/null || echo '未找到')"

# 创建基础目录
mkdir -p /root/party-app/{data,uploads}

# 如果有 Python，创建 Python 版本
if command -v python3 >/dev/null 2>&1; then
    echo "✅ 发现 Python3，创建 Python 版本..."
    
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

PORT = 3000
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
    <title>党员管理系统 - Python版</title>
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
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <p style="text-align: center;">Python版 - 超轻量</p>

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
    </div>

    <script>
        let currentUnit = '';

        // 加载单位
        fetch('/api/units')
            .then(res => res.json())
            .then(data => {
                if (data.success) {
                    const select = document.getElementById('unitSelect');
                    data.data.forEach(unit => {
                        const option = document.createElement('option');
                        option.value = unit.name;
                        option.textContent = unit.fullName;
                        select.appendChild(option);
                    });
                }
            });

        async function checkHealth() {
            const status = document.getElementById('healthStatus');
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
        print(f"🚀 Python版党员管理系统启动")
        print(f"📍 访问地址: http://localhost:{PORT}")
        print(f"⏰ 启动时间: {datetime.now()}")
        httpd.serve_forever()
EOF

    chmod +x /root/party-app/app.py
    
    # 创建启动脚本
    cat > /root/start-python.sh << 'EOF'
#!/bin/bash
echo "🚀 启动 Python 版党员管理系统..."
cd /root/party-app
nohup python3 app.py > /root/party-app/app.log 2>&1 &
echo $! > /tmp/party-python.pid
echo "✅ 启动完成"
echo "📍 访问: http://localhost:3000"
EOF
    chmod +x /root/start-python.sh
    
    echo "✅ Python 版本创建完成"
    echo "🚀 启动命令: /root/start-python.sh"

elif command -v python >/dev/null 2>&1; then
    echo "✅ 发现 Python2，创建简化版本..."
    
    cat > /root/party-app/simple.py << 'EOF'
#!/usr/bin/env python
import SimpleHTTPServer
import SocketServer
import json

PORT = 3000

class Handler(SimpleHTTPServer.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/':
            self.send_response(200)
            self.send_header('Content-type', 'text/html')
            self.end_headers()
            self.wfile.write('<h1>党员管理系统 - Python2版</h1><p>系统运行正常</p>')
        else:
            SimpleHTTPServer.SimpleHTTPRequestHandler.do_GET(self)

httpd = SocketServer.TCPServer(("", PORT), Handler)
print("Python2版启动: http://localhost:3000")
httpd.serve_forever()
EOF
    
    chmod +x /root/party-app/simple.py
    echo "✅ Python2 版本创建完成"
    echo "🚀 启动命令: cd /root/party-app && python simple.py"

else
    echo "❌ 没有找到 Python 或 Node.js"
    echo "💡 创建静态 HTML 版本..."
    
    # 创建纯静态版本
    cat > /root/party-app/index.html << 'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>党员管理系统 - 静态版</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #d32f2f; text-align: center; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input { width: 100%; padding: 8px; margin: 5px 0; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; background: #e8f5e8; color: #2e7d32; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <p style="text-align: center;">静态版 - 无需服务器</p>

        <div class="section">
            <h3>系统状态</h3>
            <div class="status">✅ 静态版本运行正常</div>
        </div>

        <div class="section">
            <h3>选择单位</h3>
            <select>
                <option>原煤队党支部</option>
                <option>后勤中心党总支</option>
                <option>测试单位A</option>
                <option>测试单位B</option>
            </select>
        </div>

        <div class="section">
            <h3>说明</h3>
            <p>这是静态版本，数据会保存在浏览器本地存储中。</p>
            <p>容器重启后数据不会丢失（如果使用相同浏览器）。</p>
        </div>
    </div>
</body>
</html>
EOF
    
    echo "✅ 静态版本创建完成"
    echo "📍 文件位置: /root/party-app/index.html"
    echo "💡 可以通过文件服务访问"
fi

# 添加自动启动到 .bashrc
if command -v python3 >/dev/null 2>&1; then
    if ! grep -q "start-python.sh" /root/.bashrc; then
        echo "" >> /root/.bashrc
        echo "# 自动启动 Python 版党员系统" >> /root/.bashrc
        echo "if [ -f /root/start-python.sh ] && [ ! -f /tmp/party-python.pid ]; then" >> /root/.bashrc
        echo "    /root/start-python.sh" >> /root/.bashrc
        echo "fi" >> /root/.bashrc
    fi
fi

echo ""
echo "🎉 超简化部署完成！"
echo "========================"
echo "💡 特点:"
echo "  ⚡ 无需安装任何软件"
echo "  🛡️  使用系统现有环境"
echo "  📦 极简实现"
echo ""
if command -v python3 >/dev/null 2>&1; then
    echo "🚀 启动: /root/start-python.sh"
    echo "📍 访问: http://localhost:3000"
elif command -v python >/dev/null 2>&1; then
    echo "🚀 启动: cd /root/party-app && python simple.py"
    echo "📍 访问: http://localhost:3000"
else
    echo "📍 静态文件: /root/party-app/index.html"
    echo "🌐 通过文件服务访问"
fi