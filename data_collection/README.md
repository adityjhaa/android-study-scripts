# Data Collection

This directory contains scripts used to collect network traffic from Android apps and process the captured traffic to extract domain, IP, and location-based information.

## Scripts

### `collect_network_traffic.zsh`

Collects network traffic for apps and stores the captured traffic as PCAP files.

This is the first step in the data collection pipeline.

### `extract_ips.zsh`

Extracts domains and IP addresses from the generated PCAP files.

This script should be run after PCAP collection is complete.

### `ip_location_map.zsh`

Maps extracted IP addresses and domains to their respective geographic locations.

The output from `extract_ips.zsh` is used as input for this step.

### `domain_info_extract.zsh`

Extracts additional information about the domains observed during traffic analysis.

### `domain_distribution.zsh`

Generates the domain country distribution data used for analysis and visualization.

### `plot_domain_distribution.py`

Creates visualizations from the domain distribution data.

The script generates heatmaps showing domain hosting distribution across countries.

## Workflow

Run the scripts in the following order:

```bash
./collect_network_traffic.zsh
./extract_ips.zsh
./ip_location_map.zsh
./domain_info_extract.zsh
./domain_distribution.zsh
python plot_domain_distribution.py
```

## Expected Pipeline

```text
PCAP collection
      ↓
Domain and IP extraction
      ↓
IP/domain location mapping
      ↓
Domain information extraction
      ↓
Domain distribution generation
      ↓
Visualization
```

## Requirements

The scripts may require the following tools depending on the stage being executed:

- `zsh`
- `tshark`
- `adb`
- Python 3
- Python packages used by `plot_domain_distribution.py`

Install the required Python packages before running the plotting script.

## Configuration

Before running the scripts, update any hardcoded paths or category variables inside the files.

In `plot_domain_distribution.py`, update values such as:

```python
CAT = "games"
PROJECT_DIR = ""
METADATA_DIR = ""
```

## Notes

- Run the scripts only after the required APKs are installed and ready for testing.
- Make sure the Android device is connected and accessible through `adb` before collecting traffic.
