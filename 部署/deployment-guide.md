# 🚀 多用户党员管理系统部署指南

## 📋 部署前准备

### 1. 服务器要求
- **操作系统**: Linux (Ubuntu 20.04+ 推荐)
- **内存**: 最低 1GB，推荐 2GB
- **存储**: 最低 10GB 可用空间
- **网络**: 公网IP，支持HTTP/HTTPS

### 2. 软件环境
- **Node.js**: 16.0.0 或更高版本
- **npm**: 8.0.0 或更高版本
- **PM2**: 进程管理器（推荐）

## 🔧 部署步骤

### 步骤1: 服务器环境准备

```bash
# 更新系统
sudo apt update && sudo apt upgrade -y

# 安装Node.js (使用NodeSource仓库)
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt-get install -y nodejs

# 验证安装
node --version
npm --version

# 安装PM2进程管理器
sudo npm install -g pm2

# 安装Nginx (可选，用于反向代理)
sudo apt install nginx -y
```

### 步骤2: 上传代码文件

```bash
# 创建项目目录
mkdir -p /var/www/party-system
cd /var/www/party-system

# 上传以下文件到服务器:
# - backend-server.js
# - package.json
# - index.html
# - script-multiuser.js (重命名为 script.js)
# - styles.css
# - 其他静态文件
```

### 步骤3: 安装依赖

```bash
# 安装Node.js依赖
npm install

# 创建必要的目录
mkdir -p data/{summary,details,logs}
mkdir -p uploads
mkdir -p public

# 将前端文件移动到public目录
mv index.html public/
mv script.js public/
mv styles.css public/
# 移动其他静态文件...
```

### 步骤4: 配置服务

```bash
# 创建PM2配置文件
cat > ecosystem.config.js << 'EOF'
module.exports = {
  apps: [{
    name: 'party-system',
    script: 'backend-server.js',
    instances: 1,
    autorestart: true,
    watch: false,
    max_memory_restart: '1G',
    env: {
      NODE_ENV: 'production',
      PORT: 3000
    }
  }]
}
EOF

# 启动应用
pm2 start ecosystem.config.js

# 设置开机自启
pm2 startup
pm2 save
```

### 步骤5: 配置Nginx反向代理 (推荐)

```bash
# 创建Nginx配置
sudo cat > /etc/nginx/sites-available/party-system << 'EOF'
server {
    listen 80;
    server_name your-domain.com;  # 替换为你的域名
    
    # 静态文件
    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }
    
    # 文件上传大小限制
    client_max_body_size 50M;
}
EOF

# 启用站点
sudo ln -s /etc/nginx/sites-available/party-system /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### 步骤6: 配置SSL证书 (推荐)

```bash
# 安装Certbot
sudo apt install certbot python3-certbot-nginx -y

# 获取SSL证书
sudo certbot --nginx -d your-domain.com

# 设置自动续期
sudo crontab -e
# 添加以下行:
# 0 12 * * * /usr/bin/certbot renew --quiet
```

## 🔐 安全配置

### 1. 防火墙设置

```bash
# 启用UFW防火墙
sudo ufw enable

# 允许必要端口
sudo ufw allow ssh
sudo ufw allow 'Nginx Full'

# 检查状态
sudo ufw status
```

### 2. 修改默认密码

编辑 `backend-server.js` 文件，修改管理员密码：

```javascript
const CONFIG = {
    adminPassword: 'your-secure-password-here', // 修改为强密码
    // ... 其他配置
};
```

### 3. 数据备份

```bash
# 创建备份脚本
cat > /var/www/party-system/backup.sh << 'EOF'
#!/bin/bash
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="/var/backups/party-system"
mkdir -p $BACKUP_DIR

# 备份数据文件
tar -czf $BACKUP_DIR/data_$DATE.tar.gz data/

# 保留最近30天的备份
find $BACKUP_DIR -name "data_*.tar.gz" -mtime +30 -delete

echo "Backup completed: $BACKUP_DIR/data_$DATE.tar.gz"
EOF

chmod +x backup.sh

# 设置定时备份 (每天凌晨2点)
sudo crontab -e
# 添加: 0 2 * * * /var/www/party-system/backup.sh
```

## 📊 监控和维护

### 1. 查看应用状态

```bash
# 查看PM2进程状态
pm2 status

# 查看应用日志
pm2 logs party-system

# 重启应用
pm2 restart party-system

# 查看系统资源使用
pm2 monit
```

### 2. 日志管理

```bash
# 设置日志轮转
pm2 install pm2-logrotate

# 配置日志保留策略
pm2 set pm2-logrotate:max_size 10M
pm2 set pm2-logrotate:retain 7
```

## 🌐 域名和DNS配置

### 1. 域名解析
- 在域名服务商处添加A记录，指向服务器IP
- 等待DNS传播（通常5-30分钟）

### 2. 测试访问
```bash
# 测试HTTP访问
curl -I http://your-domain.com

# 测试HTTPS访问
curl -I https://your-domain.com
```

## 🔧 故障排除

### 常见问题

1. **端口被占用**
```bash
# 查看端口占用
sudo netstat -tlnp | grep :3000
# 或
sudo lsof -i :3000
```

2. **权限问题**
```bash
# 修改文件权限
sudo chown -R www-data:www-data /var/www/party-system
sudo chmod -R 755 /var/www/party-system
```

3. **内存不足**
```bash
# 查看内存使用
free -h
# 创建交换文件
sudo fallocate -l 1G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

4. **数据库连接问题**
```bash
# 检查数据目录权限
ls -la data/
# 确保应用有读写权限
```

## 📈 性能优化

### 1. 启用Gzip压缩
在Nginx配置中添加：
```nginx
gzip on;
gzip_vary on;
gzip_min_length 1024;
gzip_types text/plain text/css application/json application/javascript text/xml application/xml application/xml+rss text/javascript;
```

### 2. 设置缓存
```nginx
location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg)$ {
    expires 1y;
    add_header Cache-Control "public, immutable";
}
```

## 💰 成本估算

### 云服务器推荐配置
- **阿里云ECS**: 2核2G，40GB SSD，约100-150元/月
- **腾讯云CVM**: 2核2G，50GB云盘，约80-120元/月
- **华为云ECS**: 2核2G，40GB SSD，约90-130元/月

### 域名和证书
- **域名**: 50-100元/年
- **SSL证书**: 免费 (Let's Encrypt)

## 📞 技术支持

部署过程中如遇问题，可以：
1. 查看应用日志: `pm2 logs party-system`
2. 查看Nginx日志: `sudo tail -f /var/log/nginx/error.log`
3. 检查系统资源: `htop` 或 `pm2 monit`

## 🎯 部署检查清单

- [ ] 服务器环境准备完成
- [ ] Node.js和npm安装成功
- [ ] 代码文件上传完成
- [ ] 依赖安装成功
- [ ] PM2配置和启动成功
- [ ] Nginx配置完成
- [ ] SSL证书配置完成
- [ ] 防火墙配置完成
- [ ] 管理员密码修改完成
- [ ] 备份脚本配置完成
- [ ] 域名解析配置完成
- [ ] 功能测试通过

完成以上步骤后，您的多用户党员管理系统就可以正常运行了！