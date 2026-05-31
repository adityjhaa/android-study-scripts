#!/bin/zsh

CAT=games # Update for category
PCAP_DIR="Path to directory containing PCAP files"
OUTPUT_DIR="Path of output directory"

mkdir -p "$OUTPUT_DIR"

for PCAP in "$PCAP_DIR"/*.pcap
do
    NAME=$(basename "$PCAP" .pcap)
    OUT="$OUTPUT_DIR/$NAME"

    rm -rf "$OUT"
    mkdir -p "$OUT"

    echo "[+] Processing $NAME"

    # 1. Extract ALL IPs

    tshark -r "$PCAP" -Y "ip" \
    -T fields -e ip.src -e ip.dst 2>/dev/null \
    | tr '\t' '\n' \
    | sort -u > "$OUT/all_ips.txt"

    # Public IPs only
    grep -vE '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[0-1])\.|127\.|0\.)' \
    "$OUT/all_ips.txt" > "$OUT/public_ips.txt"

    # 2. Extract TLS Domains (SNI)

    tshark -r "$PCAP" \
    -Y "tls.handshake.extensions_server_name" \
    -T fields -e tls.handshake.extensions_server_name 2>/dev/null \
    | sort -u > "$OUT/tls_domains.txt"

    # 3. Extract HTTP Domains + URLs

    HTTP_COUNT=$(tshark -r "$PCAP" -Y "http.request" 2>/dev/null | wc -l)

    if [[ "$HTTP_COUNT" -gt 0 ]]; then
        echo "   → HTTP traffic detected"

        # HTTP Host domains
        tshark -r "$PCAP" \
        -Y "http.request && http.host" \
        -T fields -e http.host 2>/dev/null \
        | sort -u > "$OUT/http_domains.txt"

        # Full URLs
        tshark -r "$PCAP" \
        -Y "http.request" \
        -T fields -e http.host -e http.request.uri 2>/dev/null \
        | awk '{print "http://" $1 $2}' \
        | sort -u > "$OUT/http_urls.txt"

    else
        echo "   → No plaintext HTTP traffic detected"
    fi

    # 4. Extract DNS Domains

    DNS_COUNT=$(tshark -r "$PCAP" -Y "dns.qry.name" 2>/dev/null | wc -l)

    if [[ "$DNS_COUNT" -gt 0 ]]; then
        echo "   → DNS traffic detected"

        tshark -r "$PCAP" \
        -Y "dns.qry.name" \
        -T fields -e dns.qry.name 2>/dev/null \
        | sort -u > "$OUT/dns_domains.txt"

    else
        echo "   → No visible DNS traffic"
    fi

    # 5. Combine ALL Domains

    rm -f "$OUT/all_domains.txt"
    touch "$OUT/all_domains.txt"

    for file in tls_domains.txt http_domains.txt dns_domains.txt
    do
        if [[ -f "$OUT/$file" ]]; then
            cat "$OUT/$file" >> "$OUT/all_domains.txt"
        fi
    done

    sort -u "$OUT/all_domains.txt" -o "$OUT/all_domains.txt"

    # 6. TLS IP ↔ Domain Mapping

    tshark -r "$PCAP" \
    -Y "tls.handshake.extensions_server_name" \
    -T fields \
    -e ip.dst \
    -e tls.handshake.extensions_server_name 2>/dev/null \
    | sort -u > "$OUT/ip_domain_map.txt"

    # 7. DNS domain → IP mapping

    tshark -r "$PCAP" \
    -Y "dns.a && dns.qry.name" \
    -T fields -e dns.qry.name -e dns.a 2>/dev/null \
    | sort -u > "$OUT/dns_ip_map.txt"

    # 8. Full Protocol Distribution

    TOTAL=$(tshark -r "$PCAP" 2>/dev/null | wc -l)

    tshark -r "$PCAP" \
    -T fields -e _ws.col.Protocol 2>/dev/null \
    | sort \
    | uniq -c \
    | sort -nr > "$OUT/protocol_counts_raw.txt"

    awk -v total="$TOTAL" '
    {
        protocol=$2
        count=$1
        percent=(count/total)*100
        printf "%-20s %10d packets  %8.2f%%\n", protocol, count, percent
    }' "$OUT/protocol_counts_raw.txt" \
    > "$OUT/protocol_distribution.txt"

    # 9. Plaintext vs Encrypted Protocol Detection
    
    echo "Encrypted Protocols:" > "$OUT/encrypted_protocols.txt"
    echo "Plaintext Protocols:" > "$OUT/plaintext_protocols.txt"
    
    while read count proto
    do
        # Encrypted protocols
        if [[ "$proto" == TLS* ]] || [[ "$proto" == QUIC* ]] || [[ "$proto" == DTLS* ]]; then
            echo "$proto" >> "$OUT/encrypted_protocols.txt"
            continue
        fi
    
        # Ignore transport / framing layers
        case "$proto" in
            DNS|TCP|UDP|IP|IPv6|ETHERNET|Frame)
                continue
                ;;
        esac
    
        # Everything else = plaintext visible protocol
        echo "$proto" >> "$OUT/plaintext_protocols.txt"
    
    done < "$OUT/protocol_counts_raw.txt"

    # Remove duplicates just in case
    sort -u "$OUT/plaintext_protocols.txt" -o "$OUT/plaintext_protocols.txt"
    sort -u "$OUT/encrypted_protocols.txt" -o "$OUT/encrypted_protocols.txt"

    # 10. Application-Layer Byte Analysis

    tshark -r "$PCAP" -q -z io,phs 2>/dev/null > "$OUT/protocol_hierarchy.txt"

    # Extract protocol + byte counts correctly
    grep "bytes:" "$OUT/protocol_hierarchy.txt" | \
    awk '
    {
        # Protocol name = first field
        proto=$1
    
        # Extract bytes number
        match($0, /bytes:([0-9]+)/, arr)
        bytes=arr[1]
    
        print proto","bytes
    }' > "$OUT/protocol_bytes_raw.csv"
    
    # Remove transport & structural layers
    grep -vE '^(raw|ip|tcp|udp|Frame|Ethernet|tcp.segments),' \
    "$OUT/protocol_bytes_raw.csv" \
    > "$OUT/application_protocol_bytes.csv"
    
    # Sum application bytes
    TOTAL_APP_BYTES=$(awk -F',' '{sum += $2} END {print sum}' \
    "$OUT/application_protocol_bytes.csv")
    
    # Encrypted = TLS / QUIC / DTLS
    ENCRYPTED_BYTES=$(awk -F',' '
    $1 ~ /^tls/ || $1 ~ /^quic/ || $1 ~ /^dtls/ {
        sum += $2
    }
    END {if (sum=="") sum=0; print sum}' "$OUT/application_protocol_bytes.csv")
    
    # DNS (metadata — exclude from ratio)
    DNS_BYTES=$(awk -F',' '
    tolower($1) ~ /^dns$/ {
        sum += $2
    }
    END {if (sum=="") sum=0; print sum}' "$OUT/application_protocol_bytes.csv")
    
    # Plaintext application protocols (exclude TLS, QUIC, DTLS, DNS)
    PLAINTEXT_BYTES=$(awk -F',' '
    $1 !~ /^tls/ &&
    $1 !~ /^quic/ &&
    $1 !~ /^dtls/ &&
    tolower($1) != "dns" {
        sum += $2
    }
    END {if (sum=="") sum=0; print sum}' "$OUT/application_protocol_bytes.csv")
    
    TOTAL_APP_BYTES=$((ENCRYPTED_BYTES + PLAINTEXT_BYTES))
    
    if [[ "$TOTAL_APP_BYTES" -eq 0 ]]; then
        ENC_PCT=0
        PLAIN_PCT=0
    else
        ENC_PCT=$(awk "BEGIN {printf \"%.2f\", ($ENCRYPTED_BYTES/$TOTAL_APP_BYTES)*100}")
        PLAIN_PCT=$(awk "BEGIN {printf \"%.2f\", ($PLAINTEXT_BYTES/$TOTAL_APP_BYTES)*100}")
    fi
    
    echo "Encrypted Bytes: $ENCRYPTED_BYTES" > "$OUT/encryption_ratio.txt"
    echo "Plaintext App Bytes: $PLAINTEXT_BYTES" >> "$OUT/encryption_ratio.txt"
    echo "DNS Bytes: $DNS_BYTES" >> "$OUT/encryption_ratio.txt"
    echo "Total App Bytes (Excl. DNS): $TOTAL_APP_BYTES" >> "$OUT/encryption_ratio.txt"
    echo "Encrypted %: $ENC_PCT%" >> "$OUT/encryption_ratio.txt"
    echo "Plaintext %: $PLAIN_PCT%" >> "$OUT/encryption_ratio.txt"

    # 11. Summary

    REPORT="$OUT/summary.txt"

    echo "=================================" > "$REPORT"
    echo "PCAP: $NAME" >> "$REPORT"
    echo "=================================" >> "$REPORT"
    echo "" >> "$REPORT"

    echo "Total Packets: $TOTAL" >> "$REPORT"
    echo "" >> "$REPORT"

    echo "Unique IPs: $(wc -l < $OUT/all_ips.txt)" >> "$REPORT"
    echo "Public IPs: $(wc -l < $OUT/public_ips.txt)" >> "$REPORT"
    echo "" >> "$REPORT"

    echo "Unique Domains: $(wc -l < $OUT/all_domains.txt)" >> "$REPORT"
    echo "" >> "$REPORT"

    echo "Protocol Distribution:" >> "$REPORT"
    echo "---------------------------------" >> "$REPORT"
    cat "$OUT/protocol_distribution.txt" >> "$REPORT"
    echo "" >> "$REPORT"

    cat "$OUT/encrypted_protocols.txt" >> "$REPORT"
    echo "" >> "$REPORT"
    
    cat "$OUT/plaintext_protocols.txt" >> "$REPORT"
    echo "" >> "$REPORT"

    echo "Application-Layer Encryption Analysis:" >> "$REPORT"
    echo "---------------------------------" >> "$REPORT"
    cat "$OUT/encryption_ratio.txt" >> "$REPORT"
    echo "" >> "$REPORT"

    echo "[+] Finished $NAME"
    echo ""

    # Cleanup
    rm -f "$OUT/protocol_distribution.txt"
    rm -f "$OUT/encrypted_protocols.txt"
    rm -f "$OUT/plaintext_protocols.txt"
    rm -f "$OUT/protocol_counts_raw.txt"

    # rm -f "$OUT/protocol_hierarchy.txt"
    rm -f "$OUT/protocol_bytes_raw.csv"
    rm -f "$OUT/application_protocol_bytes.csv"
    rm -f "$OUT/encryption_ratio.txt"

done

echo "All PCAPs processed."

