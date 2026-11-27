# sing-box TUN 模式, 与 tailscale 共存
#
# 冲突处理:
# - tailscale CGNAT(100.64.0.0/10)与 ULA(fd7a:115c:a1e0::/48)通过 route_exclude_address
#   排除在 TUN 之外, 直接走 tailscale 自己的路由表(ip rule priority 5210 < sing-box 9000)
# - 防御性加 route rule 把这两个网段送往 direct
# - ip_is_private -> direct, 保证局域网(192.168.x/10.x)不被代理劫持
# - 注意: 本机作为 tailscale exit node 时与 TUN 代理互斥, 不要同时开启

{ config, pkgs, lib, ... }:

let
  relayNodes = [
    { name = "hk-experimental"; port = 10111; }
    { name = "hk-premium-1"; port = 12102; }
    { name = "hk-premium-2"; port = 12103; }
    { name = "jp-standard-1"; port = 11111; }
    { name = "jp-standard-3"; port = 11118; }
    { name = "jp-standard-6"; port = 11114; }
    { name = "hk-standard-2"; port = 11106; }
    { name = "hk-standard-7"; port = 11105; }
  ];
  relaySecret = node: field:
    config.sops.secrets."singbox/relays/${node.name}/${field}".path;
  anytlsOutbound = {
    type = "anytls";
    server = { _secret = config.sops.secrets."singbox/server".path; };
    server_port = 443;
    password = { _secret = config.sops.secrets."singbox/anytls-password".path; };
    domain_resolver = "local";
    tls = {
      enabled = true;
      server_name = { _secret = config.sops.secrets."singbox/server".path; };
    };
  };
  laxAnyTLSOutbound = anytlsOutbound // {
    server = "lax4837.vps.defaultvalue.dev";
    password = { _secret = config.sops.secrets."singbox/lax4837/anytls-password".path; };
    tls = {
      enabled = true;
      server_name = "lax4837.vps.defaultvalue.dev";
    };
  };
in
{
  # 静态解析代理域名(备用):
  # 在 secrets.yaml 配置 singbox/hosts(hosts 格式, IPv4/IPv6 各一行)
  sops.secrets = lib.genAttrs (
    [ "singbox/server" "singbox/password" "singbox/anytls-password" "singbox/lax4837/anytls-password" "singbox/hosts" ]
    ++ lib.concatMap (node:
      map (field: "singbox/relays/${node.name}/${field}") [ "server" "password" "sni" ]
    ) relayNodes
  ) (_: {
    owner = "sing-box";
    group = "sing-box";
  }) // {
    # 完整原始订阅仅保存在 SOPS 中, 解密副本只允许 root 读取。
    "singbox/flower-trojan-yaml" = { };
  };

  systemd.services.sing-box.restartTriggers = [ config.sops.defaultSopsFile ];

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
            type = "tcp";
            tag = "local";
            server = "223.5.5.5";
          }
          {
            type = "udp";
            tag = "gateway-dns";
            server = "10.15.44.11";
            bind_interface = "wlp11s0";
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
            domain_suffix = [ "edu.cn" ];
            action = "route";
            server = "gateway-dns";
          }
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
          # 10.0.0.0/8 直连: 局域网/校园网回包不被 TUN 劫持
          route_exclude_address = [ "100.64.0.0/10" "fd7a:115c:a1e0::/48" "10.0.0.0/8" "240.0.0.0/4" ];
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
        (anytlsOutbound // {
          tag = "anytls";
          # 本机 -> Flower 专线 -> AnyTLS VPS。
          detour = "relay";
        })
        (anytlsOutbound // {
          tag = "anytls-direct";
        })
        (laxAnyTLSOutbound // {
          tag = "anytls-lax4837";
          detour = "relay";
        })
        (laxAnyTLSOutbound // {
          tag = "anytls-lax4837-direct";
        })
        {
          type = "selector";
          tag = "proxy";
          outbounds = [ "hysteria2" "anytls" "anytls-direct" "anytls-lax4837" "anytls-lax4837-direct" ];
          default = "anytls";
        }
        {
          type = "selector";
          tag = "relay";
          outbounds = map (node: "relay-${node.name}") relayNodes;
          default = "relay-hk-experimental";
          interrupt_exist_connections = true;
        }
        {
          type = "direct";
          tag = "direct";
        }
      ] ++ map (node: {
        type = "trojan";
        tag = "relay-${node.name}";
        server = { _secret = relaySecret node "server"; };
        server_port = node.port;
        password = { _secret = relaySecret node "password"; };
        domain_resolver = "local";
        tls = {
          enabled = true;
          server_name = { _secret = relaySecret node "sni"; };
          # 与订阅的 skip-cert-verify 保持一致。
          insecure = true;
        };
      }) relayNodes;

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
            domain_suffix = [ "edu.cn" ];
            action = "route";
            outbound = "direct";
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
        #   直连: curl -X PUT http://127.0.0.1:9090/proxies/proxy -d '{"name":"anytls-direct"}'
        #   lax4837: curl -X PUT http://127.0.0.1:9090/proxies/proxy -d '{"name":"anytls-lax4837"}'
        #   lax4837 直连: curl -X PUT http://127.0.0.1:9090/proxies/proxy -d '{"name":"anytls-lax4837-direct"}'
        #   专线: curl -X PUT http://127.0.0.1:9090/proxies/relay -d '{"name":"relay-jp-standard-1"}'
        # relay: 香港实验性 1 / 香港高级 1 / 香港高级 2。
        #        日本标准 1 / 3 / 6, 香港标准 2 / 7。
        # hysteria2 保留原有直连方式; 目前只有 anytls 经过 relay。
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
