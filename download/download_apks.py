import json
import subprocess
import os

# Configuration
JSON_FILE = 'Path of file containing apps list'
OUTPUT_DIR = 'Path of output directory'

GMAIL = 'Gmail address'
TOKEN = 'AAS token for the account'

def main():
    if not os.path.exists(OUTPUT_DIR):
        os.makedirs(OUTPUT_DIR)

    try:
        with open(JSON_FILE, 'r') as f:
            apps = json.load(f)
    except FileNotFoundError:
        print(f"Error: {JSON_FILE} not found.")
        return

    print(f"Found {len(apps)} apps. Starting downloads...")

    for index, app in enumerate(apps, 1):
        app_id = app.get('appId')
        title = app.get('title', 'Unknown App')

        if not app_id:
            continue

        print(f"[{index}/100] Downloading {title} ({app_id})...")

        command = ["apkeep", "-a", app_id, "-d", "google-play", "-o", "split_apk=true", "-e", GMAIL, "-t", TOKEN, OUTPUT_DIR]

        try:
            subprocess.run(command, check=True)
        except subprocess.CalledProcessError:
            print(f"Failed to download: {title}")
        except FileNotFoundError:
            print("Error: 'apkeep' not found in your PATH.")
            break

    print("\nDownload process complete!")

if __name__ == "__main__":
    main()

