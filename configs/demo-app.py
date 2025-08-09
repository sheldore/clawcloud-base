from flask import Flask, render_template_string
import os
import datetime

app = Flask(__name__)

@app.route('/')
def home():
    return render_template_string('''
    <!DOCTYPE html>
    <html>
    <head>
        <title>ClawCloud Demo App</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
            .container { max-width: 800px; margin: 0 auto; background: white; padding: 30px; border-radius: 10px; }
            h1 { color: #333; }
            .info { background: #e3f2fd; padding: 15px; border-radius: 5px; margin: 20px 0; }
            .nav { margin: 20px 0; }
            .nav a { display: inline-block; margin: 10px; padding: 10px 20px; background: #2196f3; color: white; text-decoration: none; border-radius: 5px; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>🎉 ClawCloud Demo 应用</h1>
            <div class="info">
                <p><strong>当前时间:</strong> {{ current_time }}</p>
                <p><strong>服务器:</strong> ClawCloud 基础环境</p>
                <p><strong>Python 版本:</strong> {{ python_version }}</p>
            </div>
            <div class="nav">
                <a href="/about">关于页面</a>
                <a href="/api/status">API 状态</a>
                <a href="/">返回主页</a>
            </div>
            <h3>功能展示</h3>
            <ul>
                <li>✅ Flask Web 框架</li>
                <li>✅ 动态内容渲染</li>
                <li>✅ 多页面路由</li>
                <li>✅ 响应式设计</li>
            </ul>
        </div>
    </body>
    </html>
    ''', current_time=datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S'),
         python_version=os.sys.version.split()[0])

@app.route('/about')
def about():
    return render_template_string('''
    <!DOCTYPE html>
    <html>
    <head>
        <title>关于 - ClawCloud Demo</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
            .container { max-width: 800px; margin: 0 auto; background: white; padding: 30px; border-radius: 10px; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>关于 ClawCloud Demo</h1>
            <p>这是一个运行在 ClawCloud 基础环境中的示例 Flask 应用。</p>
            <h3>特性</h3>
            <ul>
                <li>基于 Python Flask 框架</li>
                <li>支持多页面路由</li>
                <li>集成在 ClawCloud 基础镜像中</li>
                <li>通过 Nginx 反向代理访问</li>
            </ul>
            <a href="/" style="display: inline-block; margin-top: 20px; padding: 10px 20px; background: #2196f3; color: white; text-decoration: none; border-radius: 5px;">返回首页</a>
        </div>
    </body>
    </html>
    ''')

@app.route('/api/status')
def api_status():
    return {
        'status': 'running',
        'timestamp': datetime.datetime.now().isoformat(),
        'version': '1.0.0',
        'environment': 'ClawCloud'
    }

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=3001, debug=True)