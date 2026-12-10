# 灶台乱斗 联机服务器（无界面 Godot 4.3，权威服务器，UDP 24680）
# 在仓库根目录构建：docker build -f tools/pvp_server/Dockerfile -t zt-pvp-server .
# 运行：docker run -d --restart=always -p 24680:24680/udp --name zt-pvp zt-pvp-server
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 \
 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o /tmp/g.zip https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip \
 && unzip /tmp/g.zip -d /opt && mv /opt/Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot && rm /tmp/g.zip
WORKDIR /game
COPY . /game
# 先导入一次资源（服务器要读战斗场景来拿地图碰撞）
RUN godot --headless --path /game --import >/dev/null 2>&1 || true
EXPOSE 24680/udp
CMD ["godot", "--headless", "--path", "/game", "res://zt_pvp.tscn", "--", "--pvp=server", "--port=24680"]
