#!/usr/bin/env bash
# Self-owned lab only. Usage: sudo ./scans.sh eth1
IF="${1:?interface name}"; NET=192.168.56.0/24; T=192.168.56.20
OUT="scan_$(date +%Y%m%d_%H%M)"; mkdir -p "$OUT"
run(){ name=$1; shift; echo "== $name"; { time nmap "$@" --reason -oN "$OUT/$name.txt"; } 2>"$OUT/$name.time"; }
cap(){ tcpdump -i "$IF" -w "$OUT/$1.pcap" host $T 2>/dev/null & TD=$!; sleep 2; }
fin(){ sleep 2; kill $TD; wait $TD 2>/dev/null; }

# A, B, C against the lab subnet
run connect -sT --exclude 192.168.56.10 $NET
run syn     -sS --exclude 192.168.56.10 $NET
run udp     -sU --top-ports 100 --exclude 192.168.56.10 $NET

# Short captures for Wireshark
cap connect_80; run connect80 -sT -Pn -p 80 $T; fin
cap syn_80;     run syn80     -sS -Pn -p 80 $T; fin

# Timing templates, same scan type, three runs each
for t in 2 3 4; do for i in 1 2 3; do run "T${t}_run$i" -sS -Pn -p 1-1000 -T$t $T; done; done

# 10% loss on outgoing packets; removed again on exit
trap 'tc qdisc del dev "$IF" root 2>/dev/null' EXIT
tc qdisc add dev "$IF" root netem loss 10%
for r in 0 2 6; do for i in 1 2 3; do run "udploss_r${r}_run$i" -sU -Pn -p 53,69,111,137,161 --max-retries $r $T; done; done
