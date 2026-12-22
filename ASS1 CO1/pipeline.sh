#!/usr/bin/env bash
# Identification only, for the self-owned lab named in the RoE.
set -u
NET="192.168.56.0/24"
OUT="results_$(date +%Y%m%d_%H%M)"; mkdir -p "$OUT"
read -rp "RoE signed and inside the time window? (yes/no) " ok
[ "$ok" = "yes" ] || exit 1

# Discovery (excluding the attacker VM)
nmap -sn "$NET" --exclude 192.168.56.10 -oG "$OUT/alive.gnmap"
awk '/Status: Up/{print $2}' "$OUT/alive.gnmap" | grep -v '^192\.168\.56\.1$' > "$OUT/hosts.txt"

# Services, then safe vulnerability scripts (no DoS, no exploit scripts)
nmap -Pn -sV -sC -p- -iL "$OUT/hosts.txt" -oA "$OUT/services"
nmap -Pn -sV --script "vuln and not dos and not exploit" -iL "$OUT/hosts.txt" -oA "$OUT/vuln"

# Web, DNS, SMB and NFS checks
for u in http://192.168.56.20 http://192.168.56.40 http://192.168.56.40:8080; do
  n=$(echo "$u" | tr -c 'a-zA-Z0-9' '_')
  nikto -h "$u" -output "$OUT/nikto_$n.txt"
  nuclei -u "$u" -etags dos,fuzz,intrusive -o "$OUT/nuclei_$n.txt"
done
dig axfr sentrycare.lab @192.168.56.50 > "$OUT/dns_axfr.txt"
for h in $(cat "$OUT/hosts.txt"); do
  smbclient -L "//$h" -N > "$OUT/smb_$h.txt" 2>&1
  showmount -e "$h" > "$OUT/nfs_$h.txt" 2>&1
done

# Summary of open services
python3 - "$OUT" <<'PY'
import sys, csv, xml.etree.ElementTree as ET
out = sys.argv[1]
with open(out + "/summary.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["host", "port", "service", "version", "script_hits"])
    for h in ET.parse(out + "/vuln.xml").findall("host"):
        ip = h.find("address").get("addr")
        for p in h.findall("ports/port"):
            if p.find("state").get("state") != "open":
                continue
            s = p.find("service")
            a = s.attrib if s is not None else {}
            ver = (a.get("product", "") + " " + a.get("version", "")).strip()
            hits = ";".join(x.get("id") for x in p.findall("script"))
            w.writerow([ip, p.get("portid"), a.get("name", ""), ver, hits])
PY
echo "Done. Review $OUT by hand before reporting any finding."
