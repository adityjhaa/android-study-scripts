#!/bin/zsh

GREEN='\033[0;32m'
NC='\033[0m'

PROJECT_DIR="Path to project root"

CAT=games # Update for category
ANALYSIS_DIR="$PROJECT_DIR/analysis/$CAT"

mkdir -p "$ANALYSIS_DIR"

MASTER_OUTPUT="$ANALYSIS_DIR/all_domain_info.csv"
echo "App,Domain,IP,Country,ASN,ASN_Organization" > "$MASTER_OUTPUT"

for APP_DIR in "$ANALYSIS_DIR"/*
do
    [[ ! -d "$APP_DIR" ]] && continue

	APP_NAME=$(basename "$APP_DIR")

    TLS_MAP="$APP_DIR/ip_domain_map.txt"
    DNS_MAP="$APP_DIR/dns_ip_map.txt"
    IP_GEO="$APP_DIR/ip_geolocation_asn.csv"

    if [[ ! -f "$IP_GEO" ]]; then
        echo "Skipping $APP_NAME (missing IP locations)"
        continue
    fi

    echo "[+] Processing $APP_NAME"

    OUTPUT_FILE="$APP_DIR/domain_info.csv"
    echo "Domain,IP,Country,ASN,ASN_Organization" > "$OUTPUT_FILE"

    TMP_MAP="$APP_DIR/_combined_domain_ip.tmp"
    rm -f "$TMP_MAP"
    touch "$TMP_MAP"

    if [[ -f "$TLS_MAP" ]]; then
        awk '{print $2","$1}' "$TLS_MAP" >> "$TMP_MAP"
    fi

    if [[ -f "$DNS_MAP" ]]; then
        while read domain ips
        do
            [[ -z "$domain" || -z "$ips" ]] && continue

            # Split comma-separated IPs
            echo "$ips" | tr ',' '\n' | while read ip
            do
                [[ -z "$ip" ]] && continue
                echo "$domain,$ip" >> "$TMP_MAP"
            done

        done < "$DNS_MAP"
    fi

    sort -u "$TMP_MAP" -o "$TMP_MAP"

    while IFS=',' read domain ip
    do
		[[ -z "$domain" || -z "$ip" ]] && continue

        LINE=$(grep "^$ip," "$IP_GEO")

        [[ -z "$LINE" ]] && continue

        country=$(echo "$LINE" | cut -d',' -f2)
        asn=$(echo "$LINE" | cut -d',' -f3)
        org=$(echo "$LINE" | cut -d',' -f4-)

        echo "$domain,$ip,$country,$asn,$org" >> "$OUTPUT_FILE"
        echo "$APP_NAME,$domain,$ip,$country,$asn,$org" >> "$MASTER_OUTPUT"

	done < "$TMP_MAP"

    rm -f "$TMP_MAP"

    echo "[+] Done for ${APP_NAME}\n"
done

echo "${GREEN}\n[+] Done.\n${NC}"
    
