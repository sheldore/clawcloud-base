# 使用较小的基础镜像
FROM ubuntu:22.04

# 设置环境变量，避免交互式安装
ENV DEBIAN_FRONTEND=noninteractive
ENV PATH="/root/.cargo/bin:$PATH"

# 更新系统并安装必要的软件包
RUN apt-get update && apt-get install -y --no-install-recommends \
    vim \
    supervisor \
    sudo \
    openssh-server \
    iputils-ping \
    net-tools \
    curl \
    ca-certificates \
    python3 \
    python3-pip \
    python3-venv \
    build-essential \
    git \
    wget \
    unzip \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# 创建club用户并设置密码，同时将其加入sudo组
RUN useradd -m -s /bin/bash club \
    && echo "club:123456" | chpasswd \
    && usermod -aG sudo club

# 安装 Python 依赖
RUN pip3 install --no-cache-dir \
    webssh \
    supervisor \
    requests \
    flask

# 创建必要的目录
RUN mkdir -p /root/logs \
    && mkdir -p /root/apps \
    && mkdir -p /root/data \
    && mkdir -p /root/supervisord

# 将当前目录的所有文件复制到容器的 /club 目录下
COPY ./club/bin /club/bin
COPY ./club/configs /club/configs
COPY ./club/entrypoint.sh /club/entrypoint.sh

# 设置工作目录
WORKDIR /root

# 设置执行权限
RUN chmod +x /club/entrypoint.sh \
    && chmod +x /club/bin/* \
    && cp /club/bin/u* /bin/ \
    && cp /club/configs/supervisord.conf /root/supervisord/

# 暴露端口
EXPOSE 3000 5000 8888 9000

# 设置入口点
ENTRYPOINT ["/club/entrypoint.sh"]

# 设置默认命令
CMD ["/usr/bin/supervisord", "-n", "-c", "/root/supervisord/supervisord.conf"]