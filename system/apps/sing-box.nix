# sing-box TUN 模式, 与 tailscale 共存
#
# 冲突处理:
# - tailscale CGNAT(100.64.0.0/10)与 ULA(fd7a:115c:a1e0::/48)通过 route_exclude_address
#   排除在 TUN 之外, 直接走 tailscale 自己的路由表(ip rule priority 5210 < sing-box 9000)
# - 防御性加 route rule 把这两个网段送往 direct
# - ip_is_private -> direct, 保证局域网(192.168.x/10.x)不被代理劫持
# - 注意: 本机作为 tailscale exit node 时与 TUN 代理互斥, 不要同时开启

{ config, pkgs, lib, ... }:

{
  sops.secrets."singbox/server" = {
    owner = "sing-box";
    group = "sing-box";
  };
  sops.secrets."singbox/password" = {
    owner = "sing-box";
    group = "sing-box";
  };
  sops.secrets."singbox/anytls-password" = {
    owner = "sing-box";
    group = "sing-box";
  };

  # 静态解析代理域名(备用):
  # 在 secrets.yaml 配置 singbox/hosts(hosts 格式, IPv4/IPv6 各一行)
  sops.secrets."singbox/hosts" = {
    owner = "sing-box";
    group = "sing-box";
  };

  services.sing-box = {
    enable = true;
    settings = {
      # log.level = "warn";

      dns = {
        servers = [
          # 静态 hosts(备用): 启用后把 hysteria2 的 domain_resolver 改成 "hosts"
          {
            type = "hosts";
            tag = "hosts";
            path = [ config.sops.secrets."singbox/hosts".path ];
          }
          {
            type = "udp";
            tag = "local";
            server = "223.5.5.5";
          }
          {
            type = "udp";
            tag = "remote";
            server = "1.1.1.1";
            detour = "proxy";
          }
          {
            type = "udp";
            tag = "remote-v6";
            server = "2001:4860:4860::8888";
            detour = "proxy";
          }
          {
            type = "udp";
            tag = "remote-v6-backup";
            server = "2001:4860:4860::8844";
            detour = "proxy";
          }
        ];
        rules = [
          {
            action = "route";
            query_type = [ "AAAA" ];
            server = "remote-v6";
          }
          {
            action = "route";
            query_type = [ "A" ];
            server = "remote";
          }
        ];
        final = "remote";
      };

      inbounds = [
        {
          type = "tun";
          tag = "tun-in";
          interface_name = "singtun";
          mtu = 1280;
          address = [ "172.19.0.1/30" "fdfe:dcba:9876::1/126" ]; # "169.254.1.1/30"
          auto_route = true;
          strict_route = true;
          stack = "system";
          route_exclude_address = [ "100.64.0.0/10" "fd7a:115c:a1e0::/48" ];
        }
      ];

      outbounds = [
        {
          type = "hysteria2";
          tag = "hysteria2";
          server = { _secret = config.sops.secrets."singbox/server".path; };
          server_port = 443;
          # 启用 Hysteria Brutal 拥塞控制
          up_mbps = 50;
          down_mbps = 100;
          password = { _secret = config.sops.secrets."singbox/password".path; };
          domain_resolver = "local";
          # domain_resolver = "hosts"; # 启用静态 hosts 时改用这个
          tls = {
            enabled = true;
            server_name = { _secret = config.sops.secrets."singbox/server".path; };
          };
        }
        {
          type = "anytls";
          tag = "anytls";
          server = { _secret = config.sops.secrets."singbox/server".path; };
          server_port = 443;
          password = { _secret = config.sops.secrets."singbox/anytls-password".path; };
          domain_resolver = "local";
          tls = {
            enabled = true;
            server_name = { _secret = config.sops.secrets."singbox/server".path; };
          };
        }
        {
          type = "selector";
          tag = "proxy";
          outbounds = [ "hysteria2" "anytls" ];
          default = "anytls";
        }
        {
          type = "direct";
          tag = "direct";
        }
      ];

      route = {
        auto_detect_interface = true;
        default_domain_resolver = "local";
        rules = [
          {
            action = "sniff";
          }
          {
            protocol = "dns";
            action = "hijack-dns";
          }
          {
            action = "route";
            ip_cidr = [ "100.64.0.0/10" "fd7a:115c:a1e0::/48" ];
            outbound = "direct";
          }
          {
            action = "route";
            ip_is_private = true;
            outbound = "direct";
          }
        ];
        final = "proxy";
      };

      experimental = {
        # selector 只能通过 Clash API 切换:
        #   查看: curl -s http://127.0.0.1:9090/proxies
        #   切换: curl -X PUT http://127.0.0.1:9090/proxies/proxy -d '{"name":"anytls"}'
        clash_api = {
          external_controller = "127.0.0.1:9090";
        };
        # 记住上次选择的出站, 重启后不丢
        cache_file = {
          enabled = true;
        };
      };
    };
  };
}
