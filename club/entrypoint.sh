#!/bin/bash

echo "🚀 启动 ClawCloud 多应用容器环境"
echo "=================================="

# 创建必要的目录
mkdir -p /root/supervisord
mkdir -p /root/logs
mkdir -p /root/apps
mkdir -p /root/data

# 安装 uv (现代 Python 包管理器)
if ! command -v uv &> /dev/null; then
    echo "📦 安装 uv Python 包管理器..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.cargo/bin:$PATH"
    echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> /root/.bashrc
fi

# 创建 supervisord 配置
cat > /root/supervisord/supervisord.conf << 'EOF'
[unix_http_server]
file=/tmp/supervisor.sock
chmod=0700

[supervisord]
logfile=/root/logs/supervisord.log
logfile_maxbytes=50MB
logfile_backups=10
loglevel=info
pidfile=/tmp/supervisord.pid
nodaemon=true
minfds=1024
minprocs=200

[rpcinterface:supervisor]
supervisor.rpcinterface_factory = supervisor.rpcinterface:make_main_rpcinterface

[supervisorctl]
serverurl=unix:///tmp/supervisor.sock

[program:webssh]
command=python3 -m webssh --port=8888 --host=0.0.0.0
directory=/root
autostart=true
autorestart=true
stderr_logfile=/root/logs/webssh.err.log
stdout_logfile=/root/logs/webssh.out.log
user=root

[program:dufs]
command=dufs /root --port 5000 --host 0.0.0.0 --auth admin:admin123
directory=/root
autostart=true
autorestart=true
stderr_logfile=/root/logs/dufs.err.log
stdout_logfile=/root/logs/dufs.out.log
user=root

[program:party-system]
command=python3 /root/apps/party-system.py
directory=/root/apps
autostart=true
autorestart=true
stderr_logfile=/root/logs/party-system.err.log
stdout_logfile=/root/logs/party-system.out.log
user=root

[program:app-manager]
command=python3 /root/apps/app-manager.py
directory=/root/apps
autostart=true
autorestart=true
stderr_logfile=/root/logs/app-manager.err.log
stdout_logfile=/root/logs/app-manager.out.log
user=root
EOF

# 安装 Python 依赖
echo "📦 安装 Python 依赖..."
pip3 install webssh dufs supervisor

# 创建应用管理器
cat > /root/apps/app-manager.py << 'EOF'
#!/usr/bin/env python3
"""
多应用管理器 - 统一管理容器内的所有应用
"""

import http.server
import socketserver
import json
import subprocess
import os
from datetime import datetime

PORT = 9000

class AppManagerHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/' or self.path == '/index.html':
            self.send_dashboard()
        elif self.path == '/api/apps':
            self.send_apps_status()
        elif self.path == '/api/system':
            self.send_system_info()
        else:
            super().do_GET()
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_dashboard(self):
        html = '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>ClawCloud 多应用管理中心</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 0; background: #f5f5f5; }
        .header { background: #2c3e50; color: white; padding: 20px; text-align: center; }
        .container { max-width: 1200px; margin: 20px auto; padding: 0 20px; }
        .apps-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 20px; margin: 20px 0; }
        .app-card { background: white; border-radius: 8px; padding: 20px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        .app-title { font-size: 18px; font-weight: bold; margin-bottom: 10px; color: #2c3e50; }
        .app-status { padding: 5px 10px; border-radius: 4px; font-size: 12px; font-weight: bold; }
        .status-running { background: #d4edda; color: #155724; }
        .status-stopped { background: #f8d7da; color: #721c24; }
        .app-link { display: inline-block; margin: 10px 10px 0 0; padding: 8px 16px; background: #007bff; color: white; text-decoration: none; border-radius: 4px; }
        .app-link:hover { background: #0056b3; }
        .system-info { background: white; border-radius: 8px; padding: 20px; margin: 20px 0; }
        .info-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 15px; }
        .info-item { text-align: center; padding: 15px; background: #f8f9fa; border-radius: 4px; }
    </style>
</head>
<body>
    <div class="header">
        <h1>🌐 ClawCloud 多应用管理中心</h1>
        <p>统一管理容器内的所有应用服务</p>
    </div>
    
    <div class="container">
        <div class="system-info">
            <h2>📊 系统信息</h2>
            <div class="info-grid" id="systemInfo">
                <div class="info-item">
                    <h3>容器状态</h3>
                    <p id="containerStatus">运行中</p>
                </div>
                <div class="info-item">
                    <h3>运行时间</h3>
                    <p id="uptime">计算中...</p>
                </div>
                <div class="info-item">
                    <h3>Python版本</h3>
                    <p id="pythonVersion">检测中...</p>
                </div>
                <div class="info-item">
                    <h3>UV状态</h3>
                    <p id="uvStatus">检测中...</p>
                </div>
            </div>
        </div>
        
        <div class="apps-grid">
            <div class="app-card">
                <div class="app-title">🏛️ 党员管理系统</div>
                <div class="app-status status-running">运行中</div>
                <p>完整的党员信息管理系统，支持多单位管理</p>
                <a href="/party" class="app-link" target="_blank">访问应用</a>
                <a href="#" class="app-link" onclick="checkApp('party')">检查状态</a>
            </div>
            
            <div class="app-card">
                <div class="app-title">🌐 WebSSH 终端</div>
                <div class="app-status status-running">运行中</div>
                <p>网页版SSH终端，安全便捷的远程访问</p>
                <a href=":8888" class="app-link" target="_blank">访问终端</a>
                <a href="#" class="app-link" onclick="checkApp('webssh')">检查状态</a>
            </div>
            
            <div class="app-card">
                <div class="app-title">📁 DUFS 文件管理</div>
                <div class="app-status status-running">运行中</div>
                <p>网页版文件上传下载服务</p>
                <a href=":5000" class="app-link" target="_blank">访问文件</a>
                <a href="#" class="app-link" onclick="checkApp('dufs')">检查状态</a>
            </div>
            
            <div class="app-card">
                <div class="app-title">⚙️ Supervisord 管理</div>
                <div class="app-status status-running">运行中</div>
                <p>进程管理和监控服务</p>
                <a href="#" class="app-link" onclick="showSupervisorStatus()">查看状态</a>
            </div>
        </div>
        
        <div class="system-info">
            <h2>🚀 快速操作</h2>
            <button onclick="refreshAll()" class="app-link">刷新所有状态</button>
            <button onclick="showLogs()" class="app-link">查看日志</button>
            <button onclick="addNewApp()" class="app-link">添加新应用</button>
        </div>
    </div>

    <script>
        async function loadSystemInfo() {
            try {
                const response = await fetch('/api/system');
                const data = await response.json();
                
                document.getElementById('pythonVersion').textContent = data.python_version || '未知';
                document.getElementById('uvStatus').textContent = data.uv_available ? '已安装' : '未安装';
                document.getElementById('uptime').textContent = data.uptime || '未知';
            } catch (error) {
                console.error('加载系统信息失败:', error);
            }
        }

        function checkApp(appName) {
            alert(`检查 ${appName} 应用状态...`);
            // 这里可以添加具体的应用状态检查逻辑
        }

        function showSupervisorStatus() {
            alert('显示 Supervisord 状态...');
            // 这里可以添加 supervisorctl status 的结果显示
        }

        function refreshAll() {
            location.reload();
        }

        function showLogs() {
            alert('查看应用日志...');
            // 这里可以添加日志查看功能
        }

        function addNewApp() {
            const appName = prompt('请输入新应用名称:');
            if (appName) {
                alert(`准备添加应用: ${appName}`);
                // 这里可以添加新应用的配置逻辑
            }
        }

        // 页面加载时执行
        window.onload = function() {
            loadSystemInfo();
        };
    </script>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))
    
    def send_apps_status(self):
        """发送应用状态信息"""
        try:
            # 使用 supervisorctl 获取状态
            result = subprocess.run(['supervisorctl', 'status'], 
                                  capture_output=True, text=True)
            
            apps = []
            if result.returncode == 0:
                for line in result.stdout.strip().split('\n'):
                    if line:
                        parts = line.split()
                        if len(parts) >= 2:
                            apps.append({
                                'name': parts[0],
                                'status': parts[1],
                                'description': ' '.join(parts[2:]) if len(parts) > 2 else ''
                            })
            
            self.send_json({'success': True, 'apps': apps})
        except Exception as e:
            self.send_json({'success': False, 'error': str(e)})
    
    def send_system_info(self):
        """发送系统信息"""
        try:
            import sys
            import platform
            
            # 检查 uv 是否可用
            uv_available = False
            try:
                subprocess.run(['uv', '--version'], capture_output=True, check=True)
                uv_available = True
            except:
                pass
            
            # 获取系统运行时间
            try:
                with open('/proc/uptime', 'r') as f:
                    uptime_seconds = float(f.readline().split()[0])
                    uptime = f"{int(uptime_seconds // 3600)}小时{int((uptime_seconds % 3600) // 60)}分钟"
            except:
                uptime = "未知"
            
            info = {
                'python_version': f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}",
                'platform': platform.platform(),
                'uv_available': uv_available,
                'uptime': uptime,
                'pid': os.getpid(),
                'timestamp': datetime.now().isoformat()
            }
            
            self.send_json({'success': True, **info})
        except Exception as e:
            self.send_json({'success': False, 'error': str(e)})

if __name__ == "__main__":
    print(f"🚀 启动应用管理器 - 端口 {PORT}")
    
    try:
        with socketserver.TCPServer(("", PORT), AppManagerHandler) as httpd:
            print(f"📍 管理中心: http://localhost:{PORT}")
            httpd.serve_forever()
    except Exception as e:
        print(f"❌ 启动失败: {e}")
EOF

# 创建党员管理系统
cat > /root/apps/party-system.py << 'EOF'
#!/usr/bin/env python3
"""
党员管理系统 - 作为多应用环境中的一个应用
"""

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
                'timestamp': datetime.now().isoformat(),
                'data_dir': DATA_DIR
            })
        elif self.path == '/api/units':
            self.send_units()
        elif self.path == '/api/members':
            self.send_members()
        else:
            super().do_GET()
    
    def do_POST(self):
        if self.path == '/api/members':
            self.add_member()
        else:
            self.send_error(404)
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_units(self):
        units = [
            {'name': '原煤队党支部', 'fullName': '原煤队党支部'},
            {'name': '后勤中心党总支', 'fullName': '后勤中心党总支'},
            {'name': '测试单位A', 'fullName': '测试单位A'},
            {'name': '测试单位B', 'fullName': '测试单位B'}
        ]
        self.send_json({'success': True, 'data': units})
    
    def send_members(self):
        try:
            members = self.load_data()
            self.send_json({'success': True, 'data': members})
        except Exception as e:
            self.send_json({'success': False, 'error': str(e)})
    
    def add_member(self):
        try:
            content_length = int(self.headers['Content-Length'])
            post_data = self.rfile.read(content_length)
            data = json.loads(post_data.decode('utf-8'))
            
            unit = data.get('unit')
            member_info = data.get('member')
            
            if not unit or not member_info:
                self.send_json({'success': False, 'error': '缺少必要参数'})
                return
            
            members = self.load_data()
            if unit not in members:
                members[unit] = []
            
            member_info['addTime'] = datetime.now().isoformat()
            member_info['id'] = len(members[unit])
            members[unit].append(member_info)
            
            self.save_data(members)
            self.send_json({'success': True, 'message': '党员添加成功'})
            
        except Exception as e:
            self.send_json({'success': False, 'error': str(e)})
    
    def load_data(self):
        data_file = os.path.join(DATA_DIR, 'members.json')
        if os.path.exists(data_file):
            try:
                with open(data_file, 'r', encoding='utf-8') as f:
                    return json.load(f)
            except:
                pass
        return {}
    
    def save_data(self, data):
        os.makedirs(DATA_DIR, exist_ok=True)
        data_file = os.path.join(DATA_DIR, 'members.json')
        with open(data_file, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
    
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
        .nav { background: #2c3e50; padding: 10px; margin: -20px -20px 20px -20px; border-radius: 8px 8px 0 0; }
        .nav a { color: white; text-decoration: none; margin-right: 20px; }
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input { width: 100%; padding: 8px; margin: 5px 0; box-sizing: border-box; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .info { background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }
    </style>
</head>
<body>
    <div class="container">
        <div class="nav">
            <a href="/">🏠 首页</a>
            <a href=":9000">📊 管理中心</a>
            <a href=":8888">💻 终端</a>
            <a href=":5000">📁 文件</a>
        </div>
        
        <h1>🏛️ 党员管理系统</h1>
        
        <div class="info">
            <strong>🌐 多应用环境中的党员管理系统</strong><br>
            作为容器内的一个独立应用运行，通过 Supervisord 管理
        </div>

        <div class="section">
            <h3>系统状态</h3>
            <button onclick="checkHealth()">检查状态</button>
            <div id="healthStatus" class="status">点击检查</div>
        </div>

        <div class="section">
            <h3>选择单位</h3>
            <select id="unitSelect" onchange="selectUnit()">
                <option value="">请选择单位</option>
            </select>
            <button onclick="loadUnits()">加载单位</button>
        </div>

        <div class="section">
            <h3>党员信息录入</h3>
            <input type="text" id="memberName" placeholder="党员姓名 *">
            <input type="text" id="memberPosition" placeholder="职务">
            <input type="date" id="joinDate">
            <button onclick="addMember()">添加党员</button>
        </div>

        <div class="section">
            <h3>党员列表</h3>
            <div id="memberList">请先选择单位</div>
        </div>
    </div>

    <script>
        let currentUnit = '';
        let allMembers = {};

        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            status.textContent = '🔄 检查中...';
            
            try {
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = `✅ ${result.message}`;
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
                }
            } catch (error) {
                console.error('加载单位失败:', error);
            }
        }

        function selectUnit() {
            currentUnit = document.getElementById('unitSelect').value;
            updateMemberList();
        }

        async function addMember() {
            if (!currentUnit) {
                alert('请先选择单位');
                return;
            }

            const name = document.getElementById('memberName').value.trim();
            if (!name) {
                alert('请输入党员姓名');
                return;
            }

            const memberData = {
                unit: currentUnit,
                member: {
                    name: name,
                    position: document.getElementById('memberPosition').value || '党员',
                    joinDate: document.getElementById('joinDate').value
                }
            };

            try {
                const response = await fetch('/api/members', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify(memberData)
                });

                const result = await response.json();
                
                if (result.success) {
                    document.getElementById('memberName').value = '';
                    document.getElementById('memberPosition').value = '';
                    document.getElementById('joinDate').value = '';
                    await loadAllMembers();
                    updateMemberList();
                    alert('党员添加成功！');
                } else {
                    alert('添加失败: ' + result.error);
                }
            } catch (error) {
                alert('添加失败: ' + error.message);
            }
        }

        async function loadAllMembers() {
            try {
                const response = await fetch('/api/members');
                const result = await response.json();
                
                if (result.success) {
                    allMembers = result.data;
                }
            } catch (error) {
                console.error('加载党员数据失败:', error);
            }
        }

        function updateMemberList() {
            const listDiv = document.getElementById('memberList');

            if (!currentUnit) {
                listDiv.innerHTML = '请先选择单位';
                return;
            }

            const unitMembers = allMembers[currentUnit] || [];

            if (unitMembers.length === 0) {
                listDiv.innerHTML = `<p>${currentUnit} 暂无党员记录</p>`;
                return;
            }

            let html = `<h4>${currentUnit} 党员列表 (${unitMembers.length}人)</h4><ul>`;
            unitMembers.forEach(member => {
                html += `<li>${member.name} - ${member.position}</li>`;
            });
            html += '</ul>';
            listDiv.innerHTML = html;
        }

        window.onload = function() {
            checkHealth();
            loadUnits();
            loadAllMembers();
        };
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
            print(f"📍 党员系统: http://localhost:{PORT}")
            httpd.serve_forever()
    except Exception as e:
        print(f"❌ 启动失败: {e}")
EOF

# 设置执行权限
chmod +x /root/apps/*.py

echo "✅ 多应用环境初始化完成"
echo "📦 已安装: uv, webssh, dufs, supervisord"
echo "🚀 应用列表:"
echo "  - WebSSH (8888端口)"
echo "  - DUFS 文件管理 (5000端口)"
echo "  - 党员管理系统 (3000端口)"
echo "  - 应用管理中心 (9000端口)"
echo ""
echo "🎯 启动 supervisord 管理所有服务..."

# 执行传入的命令
exec "$@"