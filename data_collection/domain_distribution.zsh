#!/bin/zsh

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

PROJECT_DIR="Path to project root"

CAT=games # Update for category
ANALYSIS_DIR="$PROJECT_DIR/analysis/$CAT"

INPUT="$ANALYSIS_DIR/all_domain_info.csv"
OUTPUT="$ANALYSIS_DIR/domain_country_distribution.csv"

if [[ ! -f "$INPUT" ]]; then
    echo "${RED} [!] Input file not found."
    exit 1
fi

tail -n +2 "$INPUT" | \
awk -F',' '{print $1","$2","$4}' | \
sort -u > "$ANALYSIS_DIR/_app_domain_country.tmp"

cut -d',' -f3 "$ANALYSIS_DIR/_app_domain_country.tmp" | \
sort -u > "$ANALYSIS_DIR/_countries.tmp"

cut -d',' -f1 "$ANALYSIS_DIR/_app_domain_country.tmp" | \
sort -u > "$ANALYSIS_DIR/_apps.tmp"

echo -n "App" > "$OUTPUT"
while read country
do
    echo -n ",$country" >> "$OUTPUT"
done < "$ANALYSIS_DIR/_countries.tmp"
echo "" >> "$OUTPUT"

while read app
do
    echo -n "$app" >> "$OUTPUT"

    while read country
    do
        count=$(awk -F',' -v a="$app" -v c="$country" '
        $1==a && $3==c {count++}
        END {print count+0}' "$ANALYSIS_DIR/_app_domain_country.tmp")

        echo -n ",$count" >> "$OUTPUT"

    done < "$ANALYSIS_DIR/_countries.tmp"

    echo "" >> "$OUTPUT"

done < "$ANALYSIS_DIR/_apps.tmp"

# Cleanup
rm "$ANALYSIS_DIR/_app_domain_country.tmp"
rm "$ANALYSIS_DIR/_countries.tmp"
rm "$ANALYSIS_DIR/_apps.tmp"

echo "${GREEN}\n=== REPORT Generated ===${NC}\n"

