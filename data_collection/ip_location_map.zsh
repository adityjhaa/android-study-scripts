#!/bin/zsh

GREEN='\033[0;32m'
NC='\033[0m'

PROJECT_DIR="Path to project root"

CAT=games # Update for category
ANALYSIS_DIR="$PROJECT_DIR/analysis/$CAT"

mkdir -p "$ANALYSIS_DIR"

COUNTRY_DB="Path to GeoLite2-City.mmdb" # --- UPDATE THIS PATH ---
ASN_DB="Path to GeoLite2-ASN.mmdb" # --- UPDATE THIS PATH ---

MASTER_OUTPUT="$ANALYSIS_DIR/all_ip_geolocation_asn.csv"
echo "App,IP,Country,ASN,ASN_Organization" > "$MASTER_OUTPUT"

for APP_DIR in "$ANALYSIS_DIR"/*
do
    if [[ ! -d "$APP_DIR" ]]; then
        continue
    fi

    APP_NAME=$(basename "$APP_DIR")

    if [[ ! -f "$APP_DIR/public_ips.txt" ]]; then
        echo "Skipping $APP_NAME (no public_ips.txt)"
        continue
    fi

    echo "[+] Working for $APP_NAME"

    OUTPUT_FILE="$APP_DIR/ip_geolocation_asn.csv"
    echo "IP,Country,ASN,ASN_Organization" > "$OUTPUT_FILE"

    while read ip
    do
        if [[ -z "$ip" ]]; then
            continue
        fi

        # Country lookup
        country=$(mmdblookup --file "$COUNTRY_DB" \
        --ip "$ip" country names en 2>/dev/null \
        | grep -o '"[^"]*"' | head -n1 | tr -d '"')


        if [[ -z "$country" ]]; then
            country="Unknown"
        fi

        # ASN lookup
        asn=$(mmdblookup --file "$ASN_DB" \
            --ip "$ip" autonomous_system_number 2>/dev/null \
            | grep -Eo '[0-9]+' | head -n1)

        if [[ -z "$asn" ]]; then
            asn="Unknown"
        fi

        org=$(mmdblookup --file "$ASN_DB" \
            --ip "$ip" autonomous_system_organization 2>/dev/null \
            | grep -o '"[^"]*"' | head -n1 | tr -d '"')

        if [[ -z "$org" ]]; then
            org="Unknown"
        fi

        echo "$ip,$country,$asn,$org" >> "$OUTPUT_FILE"
        echo "$APP_NAME,$ip,$country,$asn,$org" >> "$MASTER_OUTPUT"

    done < "$APP_DIR/public_ips.txt"

done

echo "${GREEN}\n[+] DONE\n.${NC}"

