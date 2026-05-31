# APK Download

This directory contains the script used to download APK files for apps collected during the scraping stage.

## Script

### `download_apks.py`

Downloads APKs from Google Play using `apkeep`.

The script reads a JSON file containing app details, extracts each app's `appId`, and downloads the corresponding APK into the configured output directory.

## Input

A JSON file containing a list of apps.

Each app entry should contain at least:

```json
{
  "appId": "com.example.app",
  "title": "Example App"
}
```

## Output

Downloaded APK files are saved to the configured output directory.

The script downloads split APKs using:

```text
split_apk=true
```

## Configuration

Before running the script, update the following values inside `download_apks.py`:

```python
JSON_FILE = 'Path of file containing apps list'
OUTPUT_DIR = 'Path of output directory'

GMAIL = 'Gmail address'
TOKEN = 'AAS token for the account'
```

## Requirements

- Python 3
- `apkeep` installed and available in `PATH`
- Valid Google account credentials and AAS token

Check whether `apkeep` is available:

```bash
apkeep --help
```

## Usage

```bash
python download_apks.py
```

