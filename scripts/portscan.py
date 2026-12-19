#!/usr/bin/env python3
"""nmap 的兜底：纯 Python TCP connect 端口扫描。

只做 TCP 三次握手，不发任何应用层载荷；并发与速率受参数限制。
用法：
  python3 scripts/portscan.py --hosts recon/subdomains.txt --out recon/ports.txt --concurrency 5 --rate 20
"""
import argparse
import socket
import sys
import time
from concurrent.futures import ThreadPoolExecutor

DEFAULT_PORTS = [
    21, 22, 23, 25, 53, 80, 81, 88, 110, 111, 135, 139, 143, 389, 443, 445,
    465, 587, 636, 873, 993, 995, 1080, 1433, 1521, 2049, 2082, 2083, 2086,
    2087, 2095, 2096, 2375, 2376, 3000, 3306, 3389, 4443, 4848, 5000, 5432,
    5601, 5672, 5900, 5984, 6379, 7001, 7002, 8000, 8008, 8009, 8080, 8081,
    8088, 8443, 8888, 9000, 9090, 9200, 9300, 9443, 10000, 11211, 15672,
    27017, 50000,
]


def scan_one(host, port, timeout):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(timeout)
    try:
        s.connect((host, port))
        return True
    except OSError:
        return False
    finally:
        s.close()


def resolve(host):
    try:
        return socket.gethostbyname(host)
    except OSError:
        return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--hosts", required=True, help="每行一个主机名或 IP")
    ap.add_argument("--out", default="recon/ports.txt")
    ap.add_argument("--ports", default="", help="逗号分隔；默认内置常见端口")
    ap.add_argument("--concurrency", type=int, default=5)
    ap.add_argument("--rate", type=float, default=20.0, help="每秒新建连接上限")
    ap.add_argument("--timeout", type=float, default=3.0)
    args = ap.parse_args()

    ports = [int(p) for p in args.ports.split(",") if p.strip()] or DEFAULT_PORTS
    with open(args.hosts, encoding="utf-8") as fh:
        hosts = [line.strip() for line in fh if line.strip()]

    delay = 1.0 / args.rate if args.rate > 0 else 0.0
    results = []
    with ThreadPoolExecutor(max_workers=max(1, args.concurrency)) as pool:
        for host in hosts:
            ip = resolve(host)
            if ip is None:
                print("[skip] 无法解析 " + host, file=sys.stderr)
                continue
            futures = []
            for port in ports:
                futures.append((port, pool.submit(scan_one, ip, port, args.timeout)))
                if delay:
                    time.sleep(delay)
            open_ports = [p for p, f in futures if f.result()]
            for p in open_ports:
                results.append(host + "\t" + ip + "\t" + str(p) + "\topen")
            print("[done] " + host + " (" + ip + ") open=" + str(open_ports), file=sys.stderr)

    with open(args.out, "w", encoding="utf-8") as fh:
        fh.write("\n".join(results) + ("\n" if results else ""))
    print("写入 " + args.out + "，共 " + str(len(results)) + " 条开放端口")


if __name__ == "__main__":
    main()