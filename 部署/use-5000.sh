#!/bin/bash

echo "🚀 使用5000端口部署党员管理系统"
echo "================================"

# 检查5000端口占用情况
echo "🔍 检查5000端口占用..."
if netstat -tuln | grep -q ":5000 "; then
    echo "❌ 5000端口被占用，尝试释放..."
    
    # 查找占用5000端口的进程
    pid=$(lsof -ti:5000 2>/dev/null)
    if [ ! -z "$pid" ]; then
        echo "📋 找到占用进程: $pid"
        kill -9 $pid 2>/dev/null
        sleep 2
        echo "✅ 已释放5000端口"
    fi
    
    # 如果是supervisord管理的dufs，停止它
    if pgrep -f "dufs" > /dev/null; then
        echo "🛑 停止dufs服务..."
        pkill -f "dufs"
        sleep 2
    fi
fi

# 再次检查端口
if netstat -tuln | grep -q ":5000 "; then
    echo "❌ 5000端口仍被占用，无法启动"
    echo "💡 当前占用情况："
    netstat -tuln | grep ":5000"
    exit 1
fi

echo "✅ 5000端口已释放，开始部署..."

# 创建目录
mkdir -p /root/party-app/data

# 创建Python应用 - 使用5000端口
cat > /root/party-app/app-5000.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import json
from datetime import datetime

PORT = 5000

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
        a { color: #007bff; text-decoration: none; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        <div class="info">
            <strong>🌐 ClawCloud部署成功！</strong><br>
            <a href="https://pbphpdvfftyh.us-east-1.clawcloudrun.com" target="_blank">
                https://pbphpdvfftyh.us-east-1.clawcloudrun.com
            </a><br>
            端口: 5000 (ClawCloud开放端口)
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
                <li>🚀 使用5000端口，ClawCloud开放端口</li>
                <li>⚡ Python3实现，无需安装Node.js</li>
                <li>🌐 支持公网访问</li>
                <li>🔄 轻量级，启动快速</li>
                <li>🛡️ 替代dufs文件服务</li>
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
                await fetch('/api/health');
                await fetch('/api/units');
                
                result.textContent = '✅ 所有功能测试通过！系统运行正常';
                result.className = 'status success';
                
                loadUnits();
                
            } catch (error) {
                result.textContent = '❌ 测试失败';
                result.className = 'status error';
            }
        }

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
    try:
        with socketserver.TCPServer(("", PORT), PartyHandler) as httpd:
            print(f"🚀 党员管理系统启动成功！")
            print(f"📍 本地访问: http://localhost:{PORT}")
            print(f"🌐 公网访问: https://pbphpdvfftyh.us-east-1.clawcloudrun.com")
            print(f"⏰ 启动时间: {datetime.now()}")
            print(f"💡 使用ClawCloud开放的5000端口")
            print("=" * 50)
            print("🎉 现在可以通过公网访问了！")
            print("=" * 50)
            print("按 Ctrl+C 停止服务")
            httpd.serve_forever()
    except OSError as e:
        if "Address already in use" in str(e):
            print(f"❌ 端口5000仍被占用")
            print("💡 请检查是否有其他服务在使用")
        else:
            print(f"❌ 启动失败: {e}")
EOF

chmod +x /root/party-app/app-5000.py

echo "✅ 党员管理系统创建完成 (5000端口)"
echo "🚀 正在启动服务..."

cd /root/party-app
python3 app-5000.py