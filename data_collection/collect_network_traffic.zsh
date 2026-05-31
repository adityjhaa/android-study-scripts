#!/bin/zsh

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

CAT=games  # Update for category
APPS_DIR="Path of the directory containing APKs/split APKs"
PCAP_PATH="/sdcard/Download/PCAPdroid/my_capture.pcap" # Update for the path of the capture file on mobile device
OUTPUT_DIR="Path of output directory"
CAPTURE_TIME=40

TOTAL=$(ls -1A "$APPS_DIR" | wc -l)
INDEX=0

DEVICE_ABI=$(adb shell getprop ro.product.cpu.abi | tr -d '\r')
ABI32=$(adb shell getprop ro.product.cpu.abilist32 | tr -d '\r')
ABI64=$(adb shell getprop ro.product.cpu.abilist64 | tr -d '\r')

mkdir -p "$OUTPUT_DIR"

echo -e "${BLUE}[*] Using device:${NC}"
adb devices

echo -e "${GREEN}[+] Device ABI      : $DEVICE_ABI${NC}"

for item in "$APPS_DIR"/*; do
    APP_ID=""
    INSTALLED=false

    INDEX=$((INDEX + 1))
    
    if [ -d "$item" ]; then
        APP_ID=$(basename "$item")

        echo -e "\n[$INDEX/$TOTAL] WORKING for $APP_ID"

        if ls "$item"/config.armeabi_v7a.apk >/dev/null 2>&1 \
            && ! ls "$item"/config.arm64_v8a.apk >/dev/null 2>&1 \
            && [ -z "$ABI32" ]; then
            echo -e "${RED}[!] 32-bit-only app on 64-bit-only OS — skipping${NC}"
            continue
        fi
        
        APK_FILES=("$item"/*.apk)

        if [ ${#APK_FILES[@]} -eq 0 ]; then
            echo -e "${RED}[!] No APKs found in $APP_ID, skipping${NC}"
            continue
        fi

        echo -n "${BLUE} Work on this [y/n]: "
        read -k 1 reply
        echo

        if [[ "$reply" == "n" ]]; then
            echo "Skipping...${NC}"
            continue 
        elif [[ "$reply" == "y" ]]; then
            echo "Proceeding..."
        else
            echo "Invalid input. Skipping by default.${NC}"
            continue
        fi
        echo "${NC}"
        

        echo -e "${GREEN}[+] Installing via install-multiple${NC}"
        adb install-multiple -r "${APK_FILES[@]}" || {
            echo -e "${RED}[!] Install failed — skipping capture${NC}"
            continue
        }

        INSTALLED=true
    else

        if [[ "$item" != *.apk ]]; then
            echo -e "${RED}[!] Skipping non-APK: $(basename "$item")${NC}"
            continue
        fi

        APK_PATH="$item"
        APK_NAME=$(basename "$APK_PATH")
        APP_ID=$(aapt dump badging "$APK_PATH" | awk -F"'" '/package: name=/{print $2}')
    
        if [ -z "$APP_ID" ]; then
            echo -e "${RED}[!] Could not extract package name for $APK_NAME, skipping${NC}"
            continue
        fi
    
        echo -e "\n[$INDEX/$TOTAL] Processing $APK_NAME ($APP_ID)"
    
        echo -n "${BLUE} Work on this [y/n]: "
        read -k 1 reply
        echo

        if [[ "$reply" == "n" ]]; then
            echo "Skipping...${NC}"
            continue 
        elif [[ "$reply" == "y" ]]; then
            echo "Proceeding..."
        else
            echo "Invalid input. Skipping by default.${NC}"
            continue
        fi
        echo "${NC}"

        
        adb install -r "$APK_PATH" || {
            echo -e "${RED}[!] Install failed — skipping capture${NC}"
            continue
        }

        INSTALLED=true
    fi

    if ! adb shell pm list packages | grep -q "$APP_ID"; then
        echo -e "${RED}[!] Package not present after install — skipping${NC}"
        continue
    fi

    echo -e "${GREEN}[+] Starting PCAPdroid capture${NC}"

    adb shell am start -n com.emanuelef.remote_capture/.activities.CaptureCtrl \
        -e action start \
        -e api_key LQrIdO7RunvUBBkpKw0tt8cAFI7o9kQC \
        -e app_filter "$APP_ID" \
        -e pcap_dump_mode pcap_file \
        -e pcap_name my_capture.pcap
    
    sleep 2

    echo -e "${GREEN}[+] Launching app${NC}"
    adb shell monkey -p "$APP_ID" -c android.intent.category.LAUNCHER 1 || {
        echo -e "${RED}[!] No launcher activity — continuing capture anyway${NC}"
    }

    echo -e "${GREEN}[+] Waiting $CAPTURE_TIME seconds${NC}"
    sleep "$CAPTURE_TIME"

    echo -e "${GREEN}[+] Stopping app${NC}"
    adb shell am force-stop "$APP_ID"

    echo -e "${GREEN}[+] Stopping PCAPdroid capture${NC}"
    adb shell am start -n com.emanuelef.remote_capture/.activities.CaptureCtrl \
        -e action stop \
        -e api_key LQrIdO7RunvUBBkpKw0tt8cAFI7o9kQC \
        -e app_filter "$APP_ID" \
        -e pcap_dump_mode pcap_file \
        -e pcap_name my_capture.pcap


    echo -e "${GREEN}[+] Pulling pcap${NC}"
    adb pull "$PCAP_PATH" "$OUTPUT_DIR/${APP_ID}.pcap" || {
        echo -e "${RED}[!] failed to pull PCAP${NC}"
    }

    
    echo -e "${GREEN}[+] Cleaning up device${NC}"
    adb shell rm /sdcard/Download/PCAPdroid/my_capture.pcap
    if $INSTALLED; then
        adb uninstall "$APP_ID"
    fi

    echo -e "${GREEN}[✓] Done: $APP_ID${NC}"
done

echo "======================================"
echo -e "${GREEN}[✓] All APKs processed${NC}"

