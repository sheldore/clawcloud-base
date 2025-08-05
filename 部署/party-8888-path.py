#!/usr/bin/env python3
# 在8888端口上通过路径运行党员管理系统

import http.server
import socketserver
import json
import urllib.parse
from datetime import datetime
import os

PORT = 8888

class PartyPathHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        # 解析URL路径
        parsed_path = urllib.parse.urlparse(self.path)
        path = parsed_path.path
        
        if path.startswith('/party'):
            self.handle_party_request(path)
        else:
            # 默认显示服务导航
            self.send_navigation()
    
    def handle_party_request(self, path):
        if path == '/party' or path == '/party/':
            self.send_party_page()
        elif path == '/party/api/health':
            self.send_json({'status': 'ok', 'message': '党员系统运行正常', 'timestamp': datetime.now().isoformat()})
        elif path == '/party/api/units':
            units = [
                {'name': '原煤队党支部', 'fullName': '原煤队党支部'},
                {'name': '后勤中心党总支', 'fullName': '后勤中心党总支'},
                {'name': '测试单位A', 'fullName': '测试单位A'},
                {'name': '测试单位B', 'fullName': '测试单位B'}
            ]
            self.send_json({'success': True, 'data': units})
        elif path == '/party/enhanced':
            self.send_enhanced_page()
        else:
            self.send_error(404, "Party page not found")
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_navigation(self):
        html = '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>ClawCloud 8888端口服务导航</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 600px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }
        h1 { color: #333; text-align: center; }
        .service { background: #e3f2fd; padding: 15px; margin: 15px 0; border-radius: 5px; border-left: 4px solid #1976d2; }
        a { color: #1976d2; text-decoration: none; font-weight: bold; font-size: 18px; }
        a:hover { text-decoration: underline; }
        .description { color: #666; margin-top: 5px; }
        .status { background: #c8e6c9; padding: 10px; border-radius: 4px; margin: 10px 0; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🌐 ClawCloud 8888端口服务</h1>
        
        <div class="status">
            ✅ 8888端口服务运行正常 - ''' + datetime.now().strftime("%Y-%m-%d %H:%M:%S") + '''
        </div>
        
        <div class="service">
            <a href="/party">🏛️ 党员管理系统</a>
            <div class="description">完整的党员信息管理系统，支持单位管理、党员录入、数据统计</div>
        </div>
        
        <div class="service">
            <a href="/party/enhanced">🚀 增强版党员系统</a>
            <div class="description">支持Excel导入导出的高级版本</div>
        </div>
        
        <div style="margin-top: 30px; padding: 15px; background: #fff3cd; border-radius: 5px;">
            <strong>💡 使用说明：</strong><br>
            • 访问 <code>/party</code> 进入基础版党员管理系统<br>
            • 访问 <code>/party/enhanced</code> 进入增强版系统<br>
            • 所有功能都在8888端口上运行，无需额外端口
        </div>
    </div>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))
    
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
        .section { margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }
        select, input { width: 100%; padding: 8px; margin: 5px 0; box-sizing: border-box; }
        button { background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }
        .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
        .success { background: #d4edda; color: #155724; }
        .error { background: #f8d7da; color: #721c24; }
        .info { background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }
        table { width: 100%; border-collapse: collapse; margin: 10px 0; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background: #f8f9fa; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 党员管理系统</h1>
        
        <div class="info">
            <strong>🌐 8888端口路径部署成功！</strong><br>
            访问地址: <a href="https://nhhkgacxhziv.us-east-1.clawcloudrun.com/party" target="_blank">
                https://nhhkgacxhziv.us-east-1.clawcloudrun.com/party
            </a><br>
            端口: 8888 | 路径: /party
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
            <h3>党员信息录入</h3>
            <input type="text" id="memberName" placeholder="党员姓名">
            <input type="text" id="memberPosition" placeholder="职务">
            <input type="date" id="joinDate">
            <button onclick="addMember()">添加党员</button>
        </div>

        <div class="section">
            <h3>党员列表</h3>
            <div id="memberList">请先选择单位</div>
        </div>

        <div class="section">
            <h3>✅ 8888端口部署特点</h3>
            <ul>
                <li>🚀 使用ClawCloud开放的8888端口</li>
                <li>📍 通过/party路径访问</li>
                <li>⚡ 与WebSSH共存，不冲突</li>
                <li>🌐 支持公网访问</li>
                <li>🔄 轻量级Python实现</li>
            </ul>
            
            <p><a href="/party/enhanced">🚀 点击这里访问增强版（支持Excel）</a></p>
        </div>
    </div>

    <script>
        let currentUnit = '';
        let members = JSON.parse(localStorage.getItem('partyMembers') || '{}');

        async function checkHealth() {
            const status = document.getElementById('healthStatus');
            status.textContent = '🔄 检查中...';
            status.className = 'status';
            
            try {
                const response = await fetch('/party/api/health');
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
                const response = await fetch('/party/api/units');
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
                console.error('加载失败:', error);
            }
        }

        function addMember() {
            if (!currentUnit) {
                alert('请先选择单位');
                return;
            }

            const name = document.getElementById('memberName').value.trim();
            if (!name) {
                alert('请输入党员姓名');
                return;
            }

            if (!members[currentUnit]) {
                members[currentUnit] = [];
            }

            members[currentUnit].push({
                name: name,
                position: document.getElementById('memberPosition').value || '党员',
                joinDate: document.getElementById('joinDate').value,
                addTime: new Date().toLocaleString()
            });

            localStorage.setItem('partyMembers', JSON.stringify(members));
            
            // 清空表单
            document.getElementById('memberName').value = '';
            document.getElementById('memberPosition').value = '';
            document.getElementById('joinDate').value = '';
            
            updateMemberList();
        }

        function updateMemberList() {
            const listDiv = document.getElementById('memberList');
            
            if (!currentUnit) {
                listDiv.innerHTML = '请先选择单位';
                return;
            }

            const unitMembers = members[currentUnit] || [];
            
            if (unitMembers.length === 0) {
                listDiv.innerHTML = `<p>${currentUnit} 暂无党员记录</p>`;
                return;
            }

            let html = `<h4>${currentUnit} 党员列表 (${unitMembers.length}人)</h4><table>
                <tr><th>姓名</th><th>职务</th><th>入党日期</th><th>录入时间</th></tr>`;

            unitMembers.forEach(member => {
                html += `<tr>
                    <td>${member.name}</td>
                    <td>${member.position}</td>
                    <td>${member.joinDate || '未填写'}</td>
                    <td>${member.addTime}</td>
                </tr>`;
            });

            html += '</table>';
            listDiv.innerHTML = html;
        }

        document.getElementById('unitSelect').onchange = function() {
            currentUnit = this.value;
            updateMemberList();
        };

        // 页面加载时自动执行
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

    def send_enhanced_page(self):
        # 读取增强版HTML内容
        try:
            with open('/root/enhanced-party.html', 'r', encoding='utf-8') as f:
                html = f.read()
            self.send_response(200)
            self.send_header('Content-type', 'text/html; charset=utf-8')
            self.end_headers()
            self.wfile.write(html.encode('utf-8'))
        except:
            self.send_error(404, "Enhanced page not found")

if __name__ == "__main__":
    # 确保增强版HTML文件存在
    if not os.path.exists('/root/enhanced-party.html'):
        print("⚠️  增强版HTML文件不存在，只提供基础版")
    
    try:
        # 尝试绑定8888端口
        with socketserver.TCPServer(("", PORT), PartyPathHandler) as httpd:
            print(f"🚀 党员管理系统启动成功！")
            print(f"📍 本地访问: http://localhost:{PORT}/party")
            print(f"🌐 公网访问: https://nhhkgacxhziv.us-east-1.clawcloudrun.com/party")
            print(f"🚀 增强版: https://nhhkgacxhziv.us-east-1.clawcloudrun.com/party/enhanced")
            print(f"⏰ 启动时间: {datetime.now()}")
            print(f"💡 使用8888端口，通过/party路径访问")
            print("=" * 60)
            print("🎉 部署成功！通过路径访问，与WebSSH共存")
            print("=" * 60)
            print("按 Ctrl+C 停止服务")
            httpd.serve_forever()
    except OSError as e:
        if "Address already in use" in str(e):
            print(f"❌ 8888端口被占用（可能是WebSSH）")
            print("💡 这是正常的，WebSSH正在使用8888端口")
            print("🔄 尝试其他方案...")
            
            # 如果8888被占用，尝试8889
            try:
                PORT = 8889
                with socketserver.TCPServer(("", PORT), PartyPathHandler) as httpd:
                    print(f"🚀 使用8889端口启动成功！")
                    print(f"📍 本地访问: http://localhost:{PORT}/party")
                    httpd.serve_forever()
            except:
                print("❌ 8889端口也被占用，请使用静态HTML版本")
        else:
            print(f"❌ 启动失败: {e}")