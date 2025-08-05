# 🦀 爪云服务器部署指南

## 📋 推荐配置

### 镜像选择
```
镜像类型: Public
镜像名称: ubuntu:20.04
```
**或者**
```
镜像名称: ubuntu:22.04
```

### 资源配置（最小化）
- **CPU**: 0.1 - 0.2 核心
- **Memory**: 256M - 512M  
- **Storage**: 5GB - 10GB
- **Usage**: Fixed（固定资源）

### 存储配置（推荐）
在 **Advanced Configuration** → **Local Storage** 中添加：

```
挂载路径: /var/www/party-system/data
存储大小: 2GB
```

**说明：**
- 这将为应用数据创建独立的存储卷
- 确保数据在容器重启后不丢失
- 2GB 足够存储大量Excel文件和统计数据

## 🚀 一键部署步骤

### 1. 创建容器
在爪云控制台：
1. 选择 **Ubuntu 20.04** 镜像
2. 设置资源：CPU 0.1核，内存 256M，存储 5GB
3. 点击创建

### 2. 连接到容器
```bash
# 通过爪云控制台的终端连接，或使用SSH
```

### 3. 执行一键部署脚本
```bash
# 下载部署脚本
curl -O https://your-domain.com/minimal-deployment.sh

# 或者手动创建脚本文件
nano deploy.sh
# 将 minimal-deployment.sh 的内容复制粘贴进去

# 给脚本执行权限
chmod +x deploy.sh

# 执行部署
./deploy.sh
```

### 4. 手动部署（如果自动脚本失败）

#### 步骤1: 更新系统
```bash
apt update && apt upgrade -y
apt install -y curl wget gnupg2
```

#### 步骤2: 安装 Node.js
```bash
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt install -y nodejs
```

#### 步骤3: 安装 Nginx
```bash
apt install -y nginx
```

#### 步骤4: 创建项目
```bash
mkdir -p /var/www/party-system
cd /var/www/party-system

# 创建目录结构
mkdir -p data/{summary,details,logs}
mkdir -p uploads public
```

#### 步骤5: 创建服务器文件
```bash
# 创建 package.json
cat > package.json << 'EOF'
{
  "name": "party-system",
  "version": "1.0.0",
  "main": "server.js",
  "dependencies": {
    "express": "^4.18.2",
    "multer": "^1.4.5-lts.1",
    "xlsx": "^0.18.5",
    "cors": "^2.8.5"
  }
}
EOF

# 安装依赖
npm install --production
```

#### 步骤6: 上传代码文件
将以下文件上传到 `/var/www/party-system/public/` 目录：
- `index.html`
- `script.js` (使用 script-multiuser.js 并重命名)
- `styles.css`

将 `backend-server.js` 重命名为 `server.js` 并上传到 `/var/www/party-system/`

#### 步骤7: 配置 Nginx
```bash
cat > /etc/nginx/sites-available/party-system << 'EOF'
server {
    listen 80;
    server_name _;
    
    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
    
    client_max_body_size 10M;
}
EOF

ln -sf /etc/nginx/sites-available/party-system /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default
nginx -t
```

#### 步骤8: 创建系统服务
```bash
cat > /etc/systemd/system/party-system.service << 'EOF'
[Unit]
Description=Party Management System
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/var/www/party-system
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
```

#### 步骤9: 启动服务
```bash
systemctl daemon-reload
systemctl enable party-system
systemctl start party-system
systemctl reload nginx
```

## 🔧 资源优化建议

### 针对最小内存配置
如果选择 256M 内存，添加交换文件：
```bash
# 创建 256M 交换文件
fallocate -l 256M /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab
```

### 系统优化
```bash
# 减少内存使用
echo "vm.swappiness=10" >> /etc/sysctl.conf
echo "vm.vfs_cache_pressure=50" >> /etc/sysctl.conf
sysctl -p

# 清理不必要的包
apt autoremove -y
apt autoclean
```

## 📊 监控和维护

### 查看服务状态
```bash
# 查看应用状态
systemctl status party-system

# 查看实时日志
journalctl -u party-system -f

# 查看资源使用
htop
# 或
free -h
df -h
```

### 重启服务
```bash
# 重启应用
systemctl restart party-system

# 重启 Nginx
systemctl restart nginx
```

## 🌐 访问测试

部署完成后：
1. 获取容器的公网IP地址
2. 在浏览器中访问 `http://your-ip`
3. 测试功能：
   - 选择单位
   - 上传测试数据
   - 输入管理员密码：`admin123`
   - 查看统计结果

## 💰 成本估算

基于您的配置：
- **CPU**: 0.1核 ≈ $0.01/小时
- **Memory**: 256M ≈ $0.005/小时  
- **Storage**: 5GB ≈ $0.001/小时
- **总计**: 约 $0.016/小时 ≈ $12/月

## 🔐 安全建议

1. **修改默认密码**
```bash
# 编辑服务器文件
nano /var/www/party-system/server.js
# 修改 adminPassword 的值
```

2. **设置防火墙**（如果爪云支持）
```bash
# 只开放必要端口
ufw allow 22    # SSH
ufw allow 80    # HTTP
ufw enable
```

3. **定期备份**
```bash
# 备份数据
tar -czf backup_$(date +%Y%m%d).tar.gz data/
```

## 🆘 故障排除

### 常见问题

1. **服务无法启动**
```bash
journalctl -u party-system -n 50
```

2. **内存不足**
```bash
free -h
# 如果内存使用率过高，增加交换文件
```

3. **端口被占用**
```bash
netstat -tlnp | grep :3000
```

4. **权限问题**
```bash
chown -R www-data:www-data /var/www/party-system
chmod -R 755 /var/www/party-system
```

## ✅ 部署检查清单

- [ ] Ubuntu 镜像创建成功
- [ ] Node.js 安装完成
- [ ] Nginx 安装完成
- [ ] 项目文件上传完成
- [ ] 依赖安装成功
- [ ] 服务配置完成
- [ ] 应用启动成功
- [ ] 网页可以访问
- [ ] 功能测试通过
- [ ] 管理员密码修改完成

完成以上步骤后，您的系统就可以正常运行了！
#
# 📁 **存储配置详解**

### 方案一：使用独立存储卷（推荐）

在爪云控制台的 **Advanced Configuration** 中：

1. **Local Storage** 点击 **Add**
2. 配置如下：
   ```
   挂载路径: /var/www/party-system/data
   存储大小: 2GB
   ```

### 方案二：不使用独立存储（简化版）

如果不想配置独立存储，可以：
- 直接使用系统盘存储
- 数据保存在容器内部
- 重启容器数据可能丢失

### 存储目录结构

无论选择哪种方案，应用的目录结构都是：

```
/var/www/party-system/
├── server.js              # 服务器主文件
├── package.json           # 依赖配置
├── node_modules/          # Node.js依赖
├── public/                # 前端文件
│   ├── index.html
│   ├── script.js
│   └── styles.css
├── data/                  # 数据存储目录（可挂载独立存储）
│   ├── summary/           # 汇总数据
│   ├── details/           # 明细数据
│   └── logs/              # 操作日志
└── uploads/               # 临时上传文件
```

## 🔧 **部署脚本适配**

我已经在部署脚本中考虑了存储配置：

### 自动检测存储挂载
```bash
# 检查是否有独立存储卷
if mountpoint -q /var/www/party-system/data; then
    echo "✅ 检测到独立存储卷"
    chown -R www-data:www-data /var/www/party-system/data
else
    echo "📁 使用系统盘存储"
    mkdir -p /var/www/party-system/data/{summary,details,logs}
fi
```

### 数据备份建议

如果使用独立存储卷：
```bash
# 备份整个数据卷
tar -czf backup_$(date +%Y%m%d).tar.gz /var/www/party-system/data/
```

如果使用系统盘：
```bash
# 定期备份到外部（推荐）
scp -r /var/www/party-system/data/ user@backup-server:/backups/
```

## 💡 **最佳实践建议**

### 对于生产环境（推荐）：
1. ✅ 配置独立存储卷 2GB
2. ✅ 定期备份数据
3. ✅ 监控存储使用情况

### 对于测试环境：
1. ⚠️ 可以不配置独立存储
2. ⚠️ 注意数据可能丢失
3. ⚠️ 适合临时测试使用

## 🚨 **重要提醒**

1. **数据安全**：如果不配置独立存储，容器删除时数据会丢失
2. **存储监控**：定期检查存储使用情况，避免空间不足
3. **备份策略**：无论使用哪种存储方式，都要定期备份重要数据

## 📊 **存储使用估算**

基于党员管理系统的使用场景：

- **Excel文件**：每个文件约1-5MB
- **统计数据**：每个单位约10-50KB
- **日志文件**：每月约1-10MB
- **总计**：2GB存储可支持数百个单位的数据

因此，2GB的独立存储卷完全够用，还有很大余量。