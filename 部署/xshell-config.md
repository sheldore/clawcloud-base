# Xshell 连接配置指南

## 🔧 连接信息

### 当前主机信息
- **主机地址**: `tttasnfiqggw.ap-southeast-1.clawcloudrun.com`
- **协议**: SSH
- **端口**: 22 (默认)
- **用户名**: root
- **认证方式**: 密码认证 或 密钥认证

## 📝 Xshell 配置步骤

### 1. 创建新会话
1. 打开 Xshell
2. 点击 "文件" → "新建"
3. 输入会话名称: `党员管理系统服务器`

### 2. 连接设置
```
名称: 党员管理系统服务器
协议: SSH
主机: tttasnfiqggw.ap-southeast-1.clawcloudrun.com
端口号: 22
```

### 3. 用户身份验证
```
方法: Password (或 Public Key)
用户名: root
密码: [你的服务器密码]
```

### 4. 高级设置（可选）
```
保持连接间隔: 60秒
编码: UTF-8
终端类型: xterm
```

## 🚀 连接后的快速命令

连接成功后，你可以使用以下命令：

### 系统状态检查
```bash
# 检查系统状态
./check-system.sh

# 查看运行的进程
ps aux | grep node

# 查看日志
tail -f /var/log/party-system.log
```

### 应用管理
```bash
# 快速重新部署
./redeploy-quick.sh

# 检查应用状态
curl http://localhost/api/health

# 重启应用
pkill -f "node server.js"
cd /var/www/party-system && nohup node server.js > /var/log/party-system.log 2>&1 &
```

### 数据备份
```bash
# 手动备份数据
mkdir -p /data/party-system
cp -r /var/www/party-system/data /data/party-system/
cp -r /var/www/party-system/uploads /data/party-system/

# 查看备份
ls -la /data/party-system/
```

## 💡 实用技巧

### 1. 创建快捷命令别名
```bash
# 添加到 ~/.bashrc
echo "alias logs='tail -f /var/log/party-system.log'" >> ~/.bashrc
echo "alias restart='pkill -f node && cd /var/www/party-system && nohup node server.js > /var/log/party-system.log 2>&1 &'" >> ~/.bashrc
echo "alias status='curl -s http://localhost/api/health | jq'" >> ~/.bashrc

# 重新加载配置
source ~/.bashrc
```

### 2. 设置自动重连
在 Xshell 中设置：
- 连接 → 保持连接 → 发送保持连接字符串
- 间隔: 60秒
- 字符串: 空格

### 3. 文件传输
使用 Xftp 或 Xshell 内置的文件传输功能：
- 上传文件到: `/var/www/party-system/uploads/`
- 下载备份从: `/data/party-system/`

## 🔒 安全建议

1. **使用密钥认证**（推荐）
2. **定期更改密码**
3. **限制登录IP**（如果可能）
4. **定期备份重要数据**

## 📞 故障排除

### 连接失败
1. 检查主机地址是否正确
2. 确认端口22是否开放
3. 验证用户名和密码

### 连接断开
1. 检查网络连接
2. 启用保持连接功能
3. 检查服务器是否重启

### 权限问题
```bash
# 如果遇到权限问题
sudo su -
# 或者使用 sudo 前缀执行命令
```