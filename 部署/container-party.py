#!/usr/bin/env python3
# 容器化党员管理系统 - 适配容器特点

import http.server
import socketserver
import json
import os
import signal
import sys
from datetime import datetime

# 使用5000端口（ClawCloud已映射的端口）
PORT = 5000

# 数据持久化目录（挂载到/root，容器重启不丢失）
DATA_DIR = '/root/party-data'

class ContainerPartyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/' or self.path == '/index.html':
            self.send_party_page()
        elif self.path == '/api/health':
            self.send_json({
                'status': 'ok', 
                'message': '容器化党员系统运行正常',
                'timestamp': datetime.now().isoformat(),
                'pid': os.getpid(),
                'data_dir': DATA_DIR
            })
        elif self.path == '/api/units':
            self.send_units()
        elif self.path == '/api/members':
            self.send_members()
        elif self.path.startswith('/api/members/'):
            unit = self.path.split('/')[-1]
            self.send_unit_members(unit)
        else:
            super().do_GET()
    
    def do_POST(self):
        if self.path == '/api/members':
            self.add_member()
        elif self.path.startswith('/api/members/delete/'):
            self.delete_member()
        else:
            self.send_error(404)
    
    def send_json(self, data):
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, ensure_ascii=False).encode('utf-8'))
    
    def send_units(self):
        """发送单位列表"""
        units = [
            {'name': '原煤队党支部', 'fullName': '原煤队党支部'},
            {'name': '后勤中心党总支', 'fullName': '后勤中心党总支'},
            {'name': '测试单位A', 'fullName': '测试单位A'},
            {'name': '测试单位B', 'fullName': '测试单位B'}
        ]
        self.send_json({'success': True, 'data': units})
    
    def send_members(self):
        """发送所有党员数据"""
        try:
            members = self.load_data()
            self.send_json({'success': True, 'data': members})
        except Exception as e:
            self.send_json({'success': False, 'error': str(e)})
    
    def send_unit_members(self, unit):
        """发送指定单位的党员数据"""
        try:
            members = self.load_data()
            unit_members = members.get(unit, [])
            self.send_json({'success': True, 'data': unit_members})
        except Exception as e:
            self.send_json({'success': False, 'error': str(e)})
    
    def add_member(self):
        """添加党员"""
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
        """从持久化存储加载数据"""
        data_file = os.path.join(DATA_DIR, 'members.json')
        if os.path.exists(data_file):
            try:
                with open(data_file, 'r', encoding='utf-8') as f:
                    return json.load(f)
            except:
                pass
        return {}
    
    def save_data(self, data):
        """保存数据到持久化存储"""
        os.makedirs(DATA_DIR, exist_ok=True)
        data_file = os.path.join(DATA_DIR, 'members.json')
        with open(data_file, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
    
    def send_party_page(self):
        html = f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>容器化党员管理系统</title>
    <style>
        body {{ font-family: Arial, sans-serif; margin: 20px; background: #f5f5f5; }}
        .container {{ max-width: 900px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; }}
        h1 {{ color: #d32f2f; text-align: center; }}
        .section {{ margin: 20px 0; padding: 15px; border: 1px solid #ddd; border-radius: 5px; }}
        select, input, textarea {{ width: 100%; padding: 8px; margin: 5px 0; box-sizing: border-box; }}
        button {{ background: #007bff; color: white; padding: 10px 20px; border: none; border-radius: 4px; cursor: pointer; margin: 5px; }}
        .btn-success {{ background: #28a745; }}
        .btn-danger {{ background: #dc3545; }}
        .status {{ padding: 10px; margin: 10px 0; border-radius: 4px; }}
        .success {{ background: #d4edda; color: #155724; }}
        .error {{ background: #f8d7da; color: #721c24; }}
        .info {{ background: #d1ecf1; color: #0c5460; padding: 15px; border-radius: 4px; margin: 20px 0; }}
        table {{ width: 100%; border-collapse: collapse; margin: 10px 0; }}
        th, td {{ border: 1px solid #ddd; padding: 8px; text-align: left; }}
        th {{ background: #f8f9fa; }}
        .stats {{ display: flex; justify-content: space-around; flex-wrap: wrap; }}
        .stat-card {{ background: #e9ecef; padding: 15px; border-radius: 5px; text-align: center; min-width: 120px; margin: 5px; }}
        .container-info {{ background: #fff3cd; color: #856404; padding: 10px; border-radius: 4px; margin: 10px 0; }}
    </style>
</head>
<body>
    <div class="container">
        <h1>🏛️ 容器化党员管理系统</h1>
        
        <div class="info">
            <strong>🐳 容器化部署成功！</strong><br>
            公网访问: <a href="https://pbphpdvfftyh.us-east-1.clawcloudrun.com" target="_blank">
                https://pbphpdvfftyh.us-east-1.clawcloudrun.com
            </a><br>
            端口: 5000 | 进程ID: {os.getpid()} | 数据目录: {DATA_DIR}
        </div>

        <div class="container-info">
            <strong>📦 容器特点适配：</strong><br>
            • 前台进程运行 (PID=1)<br>
            • 数据持久化到/root目录<br>
            • 使用已映射的5000端口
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
            <button onclick="loadUnits()" class="btn-success">刷新单位</button>
        </div>

        <div class="section">
            <h3>党员信息录入</h3>
            <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 10px;">
                <input type="text" id="memberName" placeholder="党员姓名 *">
                <input type="text" id="memberGender" placeholder="性别">
                <input type="text" id="memberPosition" placeholder="职务">
                <input type="date" id="joinDate">
                <input type="text" id="memberPhone" placeholder="联系电话">
                <input type="text" id="memberEducation" placeholder="学历">
            </div>
            <textarea id="memberNotes" placeholder="备注信息" rows="2"></textarea>
            <button onclick="addMember()" class="btn-success">添加党员</button>
            <button onclick="clearForm()">清空表单</button>
        </div>

        <div class="section">
            <h3>党员列表</h3>
            <div id="memberList">请先选择单位</div>
        </div>

        <div class="section">
            <h3>数据统计</h3>
            <div class="stats" id="statistics">
                <div class="stat-card">
                    <h4>总单位数</h4>
                    <p id="totalUnits">4</p>
                </div>
                <div class="stat-card">
                    <h4>总党员数</h4>
                    <p id="totalMembers">0</p>
                </div>
                <div class="stat-card">
                    <h4>当前单位</h4>
                    <p id="currentUnitMembers">0</p>
                </div>
                <div class="stat-card">
                    <h4>数据文件</h4>
                    <p id="dataStatus">检查中</p>
                </div>
            </div>
        </div>

        <div class="section">
            <h3>✅ 容器化特点</h3>
            <ul>
                <li>🐳 <strong>前台进程</strong> - 作为容器主进程运行</li>
                <li>💾 <strong>数据持久化</strong> - 数据保存到/root挂载目录</li>
                <li>🌐 <strong>端口映射</strong> - 使用ClawCloud映射的5000端口</li>
                <li>🔄 <strong>容器重启恢复</strong> - 数据不丢失，自动恢复</li>
                <li>⚡ <strong>轻量化</strong> - 单一Python进程，资源占用少</li>
                <li>📱 <strong>云原生</strong> - 完全适配容器环境</li>
            </ul>
        </div>
    </div>

    <script>
        let currentUnit = '';
        let allMembers = {{}};

        async function checkHealth() {{
            const status = document.getElementById('healthStatus');
            status.textContent = '🔄 检查中...';
            status.className = 'status';
            
            try {{
                const response = await fetch('/api/health');
                const result = await response.json();
                status.textContent = `✅ ${{result.message}} - PID: ${{result.pid}}`;
                status.className = 'status success';
                
                document.getElementById('dataStatus').textContent = 
                    result.data_dir ? '正常' : '异常';
            }} catch (error) {{
                status.textContent = `❌ 连接失败: ${{error.message}}`;
                status.className = 'status error';
            }}
        }}

        async function loadUnits() {{
            try {{
                const response = await fetch('/api/units');
                const result = await response.json();
                
                if (result.success) {{
                    const select = document.getElementById('unitSelect');
                    select.innerHTML = '<option value="">请选择单位</option>';
                    
                    result.data.forEach(unit => {{
                        const option = document.createElement('option');
                        option.value = unit.name;
                        option.textContent = unit.fullName;
                        select.appendChild(option);
                    }});
                }}
            }} catch (error) {{
                console.error('加载单位失败:', error);
            }}
        }}

        async function loadAllMembers() {{
            try {{
                const response = await fetch('/api/members');
                const result = await response.json();
                
                if (result.success) {{
                    allMembers = result.data;
                    updateStatistics();
                }}
            }} catch (error) {{
                console.error('加载党员数据失败:', error);
            }}
        }}

        function selectUnit() {{
            currentUnit = document.getElementById('unitSelect').value;
            updateMemberList();
            updateStatistics();
        }}

        async function addMember() {{
            if (!currentUnit) {{
                alert('请先选择单位');
                return;
            }}

            const name = document.getElementById('memberName').value.trim();
            if (!name) {{
                alert('请输入党员姓名');
                return;
            }}

            const memberData = {{
                unit: currentUnit,
                member: {{
                    name: name,
                    gender: document.getElementById('memberGender').value,
                    position: document.getElementById('memberPosition').value || '党员',
                    joinDate: document.getElementById('joinDate').value,
                    phone: document.getElementById('memberPhone').value,
                    education: document.getElementById('memberEducation').value,
                    notes: document.getElementById('memberNotes').value
                }}
            }};

            try {{
                const response = await fetch('/api/members', {{
                    method: 'POST',
                    headers: {{
                        'Content-Type': 'application/json',
                    }},
                    body: JSON.stringify(memberData)
                }});

                const result = await response.json();
                
                if (result.success) {{
                    clearForm();
                    await loadAllMembers();
                    updateMemberList();
                    alert('党员添加成功！');
                }} else {{
                    alert('添加失败: ' + result.error);
                }}
            }} catch (error) {{
                alert('添加失败: ' + error.message);
            }}
        }}

        function clearForm() {{
            document.getElementById('memberName').value = '';
            document.getElementById('memberGender').value = '';
            document.getElementById('memberPosition').value = '';
            document.getElementById('joinDate').value = '';
            document.getElementById('memberPhone').value = '';
            document.getElementById('memberEducation').value = '';
            document.getElementById('memberNotes').value = '';
        }}

        function updateMemberList() {{
            const listDiv = document.getElementById('memberList');

            if (!currentUnit) {{
                listDiv.innerHTML = '请先选择单位';
                return;
            }}

            const unitMembers = allMembers[currentUnit] || [];

            if (unitMembers.length === 0) {{
                listDiv.innerHTML = `<p>${{currentUnit}} 暂无党员记录</p>`;
                return;
            }}

            let html = `<h4>${{currentUnit}} 党员列表 (${{unitMembers.length}}人)</h4><table>
                <tr><th>姓名</th><th>性别</th><th>职务</th><th>入党日期</th><th>联系电话</th><th>录入时间</th></tr>`;

            unitMembers.forEach(member => {{
                const addTime = member.addTime ? new Date(member.addTime).toLocaleString() : '-';
                html += `<tr>
                    <td>${{member.name}}</td>
                    <td>${{member.gender || '-'}}</td>
                    <td>${{member.position}}</td>
                    <td>${{member.joinDate || '-'}}</td>
                    <td>${{member.phone || '-'}}</td>
                    <td>${{addTime}}</td>
                </tr>`;
            }});

            html += '</table>';
            listDiv.innerHTML = html;
        }}

        function updateStatistics() {{
            let totalMembers = 0;
            Object.values(allMembers).forEach(unitMembers => {{
                totalMembers += unitMembers.length;
            }});

            document.getElementById('totalMembers').textContent = totalMembers;
            document.getElementById('currentUnitMembers').textContent = 
                currentUnit ? (allMembers[currentUnit] || []).length : 0;
        }}

        // 页面加载时自动执行
        window.onload = function() {{
            checkHealth();
            loadUnits();
            loadAllMembers();
        }};
    </script>
</body>
</html>'''
        self.send_response(200)
        self.send_header('Content-type', 'text/html; charset=utf-8')
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))

def signal_handler(signum, frame):
    """优雅关闭处理"""
    print(f"\n🛑 收到信号 {signum}，正在关闭服务...")
    sys.exit(0)

if __name__ == "__main__":
    # 注册信号处理器
    signal.signal(signal.SIGTERM, signal_handler)
    signal.signal(signal.SIGINT, signal_handler)
    
    print("🐳 启动容器化党员管理系统...")
    print(f"📦 进程ID: {os.getpid()}")
    print(f"💾 数据目录: {DATA_DIR}")
    
    # 确保数据目录存在
    os.makedirs(DATA_DIR, exist_ok=True)
    
    try:
        # 创建服务器，作为前台进程运行
        with socketserver.TCPServer(("", PORT), ContainerPartyHandler) as httpd:
            print(f"🚀 容器化党员管理系统启动成功！")
            print(f"📍 本地访问: http://localhost:{PORT}")
            print(f"🌐 公网访问: https://pbphpdvfftyh.us-east-1.clawcloudrun.com")
            print(f"⏰ 启动时间: {datetime.now()}")
            print(f"🐳 容器特点: 前台进程 | 数据持久化 | 端口映射")
            print("=" * 60)
            print("🎉 容器化部署完成！适配所有容器特点")
            print("=" * 60)
            
            # 作为前台进程持续运行
            httpd.serve_forever()
            
    except OSError as e:
        print(f"❌ 启动失败: {e}")
        sys.exit(1)
    except KeyboardInterrupt:
        print("\n🛑 服务已停止")
        sys.exit(0)