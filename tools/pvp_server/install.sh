#!/bin/bash
# 灶台乱斗 联机服务器一键安装（Ubuntu 22.04/24.04，root 运行）
# curl -fsSL https://raw.githubusercontent.com/wpo23996-jpg/wpo-van/p0-v3-development/tools/pvp_server/install.sh | bash
# 只下载服务器需要的几个脚本 + 事先烤好的地图，不需要美术资源。再跑一次 = 更新到分支最新版并重启。
set -e
BR=${BR:-p0-v3-development}
RAW=https://raw.githubusercontent.com/wpo23996-jpg/wpo-van/$BR
DIR=/opt/zt-pvp
echo "== 1/4 安装依赖"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq && apt-get install -y -qq curl unzip ca-certificates libfontconfig1 >/dev/null
echo "== 2/4 Godot 4.3"
if [ ! -x /usr/local/bin/godot ]; then
  curl -fsSL -o /tmp/g.zip https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip
  unzip -oq /tmp/g.zip -d /tmp/g && mv /tmp/g/Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot && rm -rf /tmp/g /tmp/g.zip
fi
echo "== 3/4 服务器脚本"
mkdir -p $DIR/scripts/pvp
for f in pvp_main.gd pvp_server.gd pvp_match.gd pvp_rules.gd pvp_wire.gd pvp_layout.gd pvp_client.gd zt_skill.gd zt_fat.gd zt_stew_k.gd pvp_stew.gd zt_brew_k.gd pvp_brew.gd zt_king_k.gd pvp_king.gd zt_swap_k.gd pvp_swap.gd pvp_rank_wire.gd pvp_rank_server.gd pvp_name_filter.gd name_block.dat pvp_layouts.txt; do
  curl -fsSL -o $DIR/scripts/pvp/$f "$RAW/scripts/pvp/$f?$(date +%s)"
done
curl -fsSL -o $DIR/zt_pvp.tscn "$RAW/zt_pvp.tscn?$(date +%s)"
printf 'config_version=5\n\n[application]\n\nconfig/name="zt-pvp-server"\nrun/main_scene="res://zt_pvp.tscn"\nconfig/features=PackedStringArray("4.3")\n' > $DIR/project.godot
id ztpvp >/dev/null 2>&1 || useradd -r -m -d /var/lib/ztpvp -s /usr/sbin/nologin ztpvp
chown -R ztpvp $DIR
echo "== 4/4 开机自启 + 防火墙"
# 排位中心（全球排行榜、每周段位牌）只在悉尼这台跑；四台对战服打完一局都把结果报给它
RANK_HOST=207.148.83.66
RC=$(curl -s --max-time 3 http://169.254.169.254/v1.json | grep -o '"regioncode":"[A-Za-z]*"' | cut -d'"' -f4 | tr 'A-Z' 'a-z')
cat > /etc/systemd/system/zt-pvp.service <<UNIT
[Unit]
Description=Zaotai PvP server
After=network-online.target
[Service]
User=ztpvp
WorkingDirectory=$DIR
ExecStart=/usr/local/bin/godot --headless --path $DIR res://zt_pvp.tscn -- --pvp=server --port=24680 --rank=$RANK_HOST:24690
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable -q zt-pvp
systemctl restart zt-pvp
if command -v ufw >/dev/null; then ufw allow 22/tcp >/dev/null; ufw allow 24680/udp >/dev/null; fi
if [ "$RC" = "syd" ]; then
  echo "== 这台是悉尼：装排位中心（UDP 24690）"
  mkdir -p /var/lib/ztrank
  # 国家 IP 表（sapics/ip-location-db 的 user-country，PDDL 公共领域，免署名），用来给排行榜配国旗
  curl -fsSL -o /var/lib/ztrank/geo.csv.new https://raw.githubusercontent.com/sapics/ip-location-db/main/user-country/user-country-ipv4.csv && mv /var/lib/ztrank/geo.csv.new /var/lib/ztrank/geo.csv || echo "!!! 国家 IP 表下载失败（排行榜会改用手机系统地区）"
  chown -R ztpvp /var/lib/ztrank
  cat > /etc/systemd/system/zt-rank.service <<UNIT
[Unit]
Description=Zaotai rank center
After=network-online.target
[Service]
User=ztpvp
WorkingDirectory=$DIR
ExecStart=/usr/local/bin/godot --headless --path $DIR res://zt_pvp.tscn -- --pvp=rank --rank-port=24690 --rank-dir=/var/lib/ztrank --geo=/var/lib/ztrank/geo.csv
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload
  systemctl enable -q zt-rank
  systemctl restart zt-rank
  if command -v ufw >/dev/null; then ufw allow 24690/udp >/dev/null; fi
fi
sleep 6
# 机房位置（上面从 Vultr 机器内部的元数据接口读到的 RC）翻成中文城市
case "$RC" in
  syd) CN=悉尼;; mel) CN=墨尔本;; sgp) CN=新加坡;; nrt) CN=东京;; itm) CN=大阪;; icn) CN=首尔;;
  bom) CN=孟买;; del) CN=德里;; blr) CN=班加罗尔;; lax) CN=洛杉矶;; sjc) CN=硅谷;; sea) CN=西雅图;;
  dfw) CN=达拉斯;; ord) CN=芝加哥;; atl) CN=亚特兰大;; mia) CN=迈阿密;; ewr) CN=新泽西;; yto) CN=多伦多;;
  hnl) CN=檀香山;; lhr) CN=伦敦;; par) CN=巴黎;; fra) CN=法兰克福;; ams) CN=阿姆斯特丹;; mad) CN=马德里;;
  waw) CN=华沙;; sto) CN=斯德哥尔摩;; jnb) CN=约翰内斯堡;; sao) CN=圣保罗;; mex) CN=墨西哥城;; scl) CN=圣地亚哥;; tlv) CN=特拉维夫;;
  *) CN="未知($RC)";;
esac
IP=$(curl -s --max-time 3 http://169.254.169.254/v1/interfaces/0/ipv4/address 2>/dev/null)
if [ "$RC" = "syd" ]; then
  if journalctl -u zt-rank --no-pager -n 30 | grep -q "RANK_SERVER ready"; then
    echo "=========== 排位中心也在运行（UDP 24690）：$(journalctl -u zt-rank --no-pager -n 30 | grep -o 'players=[0-9]* geo=[0-9]*' | tail -1) ==========="
  else
    echo "!!! 排位中心没看到启动成功，把下面几行截图发回来"; journalctl -u zt-rank --no-pager -n 15
  fi
fi
if journalctl -u zt-pvp --no-pager -n 50 | grep -q "PVP_SERVER ready"; then
  echo "=========== 装好了：联机服务器在运行（UDP 24680）==========="
  echo "=========== 这台服务器：$CN  $RC  $IP ==========="
else
  echo "!!! 没看到启动成功，把下面几行截图发回来"; journalctl -u zt-pvp --no-pager -n 20
fi
