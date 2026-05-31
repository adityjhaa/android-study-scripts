import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import os
import json

from deep_translator import GoogleTranslator
from geotext import GeoText
import pycountry

CAT = "games" # Change for category
PROJECT_DIR = "" # Path to project root
BASE_DIR = f"{PROJECT_DIR}/analysis/{CAT}"
METADATA_DIR = "" # Path to directory containing metadata JSON files 

CACHE_FILE = os.path.join(BASE_DIR, "translation_cache.json")
APP_COUNTRY_MAP_FILE = os.path.join(BASE_DIR, "app_country_map.json")

# Load translation cache
if os.path.exists(CACHE_FILE):
    with open(CACHE_FILE, "r", encoding="utf-8") as f:
        translation_cache = json.load(f)
else:
    translation_cache = {}

# Load app→country map if available (avoids geocoding entirely)
if os.path.exists(APP_COUNTRY_MAP_FILE):
    with open(APP_COUNTRY_MAP_FILE, "r", encoding="utf-8") as f:
        app_country_map = json.load(f)
    print("Loaded app_country_map.json — skipping geocoding.")
else:
    app_country_map = None
    print("app_country_map.json not found — will use geocoding fallback.")


def translate_text(text):
    if text in translation_cache:
        return translation_cache[text]
    try:
        translated = GoogleTranslator(source='auto', target='en').translate(text)
        translation_cache[text] = translated
        return translated
    except Exception:
        translation_cache[text] = text
        return text


def extract_country(text):
    if "Korea" in text:
        return "South Korea"
    places = GeoText(text)
    if places.countries:
        return places.countries[0]
    for country in pycountry.countries:
        if country.name.lower() in text.lower():
            return country.name
    return "Unknown"


def get_developer_country(app_id, metadata_file):
    if app_country_map is not None:
        return app_country_map.get(app_id, "Unknown")
    try:
        with open(metadata_file, "r", encoding="utf-8") as f:
            data = json.load(f)
        address = data.get("developerLegalAddress", "")
        if not address:
            return "Unknown"
        translated = translate_text(address)
        return extract_country(translated)
    except Exception:
        return "Unknown"


def get_installs(metadata_file):
    try:
        with open(metadata_file, "r", encoding="utf-8") as f:
            data = json.load(f)
        raw = data.get("maxInstalls", "") or data.get("installs", "")
        if isinstance(raw, str):
            raw = raw.replace(",", "").replace("+", "").strip()
        return raw
    except Exception:
        return ""


def format_installs(value):
    try:
        n = int(value)
        if n >= 1_000_000_000:
            return f"{n / 1_000_000_000:.1f}B"
        elif n >= 1_000_000:
            return f"{n / 1_000_000:.1f}M"
        elif n >= 1_000:
            return f"{n / 1_000:.0f}K"
        else:
            return str(n)
    except (ValueError, TypeError):
        return str(value) if value else "N/A"


def installs_sort_key(raw):
    s = str(raw).replace(",", "").replace("+", "").strip()
    return int(s) if s.isdigit() else 0


# ---------------------------------------------------------------------------
# Load data
# ---------------------------------------------------------------------------
print(f"Processing: {CAT}")

INPUT_FILE = os.path.join(BASE_DIR, "domain_country_distribution.csv")
OUTPUT_DIR = BASE_DIR
os.makedirs(OUTPUT_DIR, exist_ok=True)

df = pd.read_csv(INPUT_FILE)
df.set_index("App", inplace=True)
heatmap_df = df.copy()

# Gather side-column data (in original CSV order)
developer_countries = []
installs_all = []
for app in df.index:
    metadata_file = os.path.join(METADATA_DIR, f"{app}.json")
    if os.path.exists(metadata_file):
        country  = get_developer_country(app, metadata_file)
        installs = get_installs(metadata_file)
    else:
        country  = get_developer_country(app, "")
        installs = ""
    developer_countries.append(country)
    installs_all.append(installs)

# Build a master dataframe with all columns for easy reordering
master = heatmap_df.copy()
master["_dev_country"]   = developer_countries
master["_installs_raw"]  = [installs_sort_key(v) for v in installs_all]
master["_installs_fmt"]  = [format_installs(v) for v in installs_all]

country_cols = list(heatmap_df.columns)

def make_view(frame):
    """Return (heatmap_df, dev_country_labels, installs_labels, total_labels, app_index)."""
    hm   = frame[country_cols]
    dev  = frame["_dev_country"].tolist()
    inst = frame["_installs_fmt"].tolist()
    tot  = hm.sum(axis=1).astype(int).tolist()
    return hm, dev, inst, tot, frame.index


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------
FIG_WIDTH, FIG_HEIGHT = 30, 20
SIDE_FRACTION = 0.25
HEADER_ROW = -1.2
SIDE_FS    = 12
HEADER_FS  = 12


def max_label_len(labels, header):
    return max(len(header), max((len(str(l)) for l in labels), default=1))


def compute_layout(hm_df, dev_labels, inst_labels, tot_labels):
    n_cols = len(hm_df.columns)
    side_width_total = SIDE_FRACTION / (1 - SIDE_FRACTION) * (n_cols - 1)
    COL_GAP = side_width_total * 0.04
    usable  = side_width_total - 4 * COL_GAP

    len_sum = (max_label_len(tot_labels,  "Total") +
               max_label_len(dev_labels,  "Developer Country") +
               max_label_len(inst_labels, "Installs"))

    w_tot  = usable * max_label_len(tot_labels,  "Total")               / len_sum
    w_dev  = usable * max_label_len(dev_labels,  "Developer Country")   / len_sum
    w_inst = usable * max_label_len(inst_labels, "Installs")            / len_sum

    x_tot  = n_cols - 0.5 + COL_GAP
    x_dev  = x_tot  + w_tot  + COL_GAP
    x_inst = x_dev  + w_dev  + COL_GAP
    x_end  = x_inst + w_inst + 0.5

    return dict(w_tot=w_tot, w_dev=w_dev, w_inst=w_inst,
                x_tot=x_tot, x_dev=x_dev, x_inst=x_inst, x_end=x_end,
                COL_GAP=COL_GAP)


def draw_side_column(ax, x_start, col_w, header, labels, n_rows,
                     bg_color="#f5f5f5", border_color="black"):
    rect = mpatches.FancyBboxPatch(
        (x_start - 0.05, -0.5), col_w + 0.1, n_rows,
        boxstyle="square,pad=0", facecolor=bg_color,
        edgecolor=border_color, linewidth=0.8, zorder=2,
    )
    ax.add_patch(rect)
    ax.text(x_start + col_w / 2, HEADER_ROW, header,
            ha='center', va='center', fontsize=HEADER_FS, fontweight='bold', zorder=3)
    for i, label in enumerate(labels):
        ax.text(x_start + col_w / 2, i, str(label),
                ha='center', va='center', fontsize=SIDE_FS, zorder=3)
        ax.hlines(i - 0.5, x_start - 0.05, x_start + col_w + 0.05,
                  colors=border_color, linewidth=0.4, zorder=3)
    ax.hlines(n_rows - 0.5, x_start - 0.05, x_start + col_w + 0.05,
              colors=border_color, linewidth=0.4, zorder=3)


def render_heatmap(frame, output_filename, title_suffix=""):
    hm, dev_labels, inst_labels, tot_labels, app_index = make_view(frame)
    layout = compute_layout(hm, dev_labels, inst_labels, tot_labels)

    n_cols = len(hm.columns)
    n_rows = len(hm)
    data   = hm.values

    fig, ax = plt.subplots(figsize=(FIG_WIDTH, FIG_HEIGHT))

    im = ax.imshow(data, aspect='auto', cmap='inferno_r')
    plt.colorbar(im, ax=ax, label="Number of Domains", shrink=0.6)

    ax.set_xticks(np.arange(n_cols))
    ax.set_xticklabels(list(hm.columns), rotation=90, fontsize=16)
    ax.set_yticks(np.arange(n_rows))
    ax.set_yticklabels(app_index, fontsize=9)

    ax.set_title(f"Domain Hosting Distribution Heatmap ({CAT}){title_suffix}",
                 fontsize=14, pad=12)
    ax.set_xlabel("Countries", fontsize=12)
    ax.set_ylabel("Apps", fontsize=12)

    # Cell annotations
    norm = plt.Normalize(vmin=data.min(), vmax=data.max())
    cmap = plt.cm.inferno_r
    for i in range(data.shape[0]):
        for j in range(data.shape[1]):
            value = data[i, j]
            rgba  = cmap(norm(value))
            brightness = rgba[0]*0.299 + rgba[1]*0.587 + rgba[2]*0.114
            ax.text(j, i, str(value), ha='center', va='center',
                    color="black" if brightness > 0.5 else "white", fontsize=15)

    # Minor gridlines
    ax.set_xticks(np.arange(-0.5, n_cols, 1), minor=True)
    ax.set_yticks(np.arange(-0.5, n_rows, 1), minor=True)
    ax.grid(which='minor', color='black', linestyle='-', linewidth=0.4)
    ax.tick_params(which='minor', bottom=False, left=False)

    # Side columns
    draw_side_column(ax, layout["x_tot"],  layout["w_tot"],  "Total",
                     tot_labels,  n_rows, bg_color="#e8f4e8")
    draw_side_column(ax, layout["x_dev"],  layout["w_dev"],  "Developer Country",
                     dev_labels,  n_rows, bg_color="#e8e8f4")
    draw_side_column(ax, layout["x_inst"], layout["w_inst"], "Installs",
                     inst_labels, n_rows, bg_color="#f4f0e8")

    # Horizontal gridlines across all columns
    x_end = layout["x_end"]
    for i in range(n_rows + 1):
        ax.hlines(i - 0.5, xmin=-0.5, xmax=x_end,
                  colors='black', linewidth=0.4, zorder=1)

    # Thick separator after heatmap
    ax.vlines(n_cols - 0.5, ymin=-0.5, ymax=n_rows - 0.5,
              colors='black', linewidth=1.5, zorder=4)

    # Outer bounding box
    ax.add_patch(mpatches.FancyBboxPatch(
        (-0.5, -0.5), x_end, n_rows,
        boxstyle="square,pad=0", facecolor='none',
        edgecolor='black', linewidth=1.5, zorder=5,
    ))

    ax.set_xlim(-0.5, x_end)
    ax.set_ylim(n_rows - 0.5, -0.5)

    plt.tight_layout()
    plt.savefig(os.path.join(OUTPUT_DIR, output_filename), dpi=150, bbox_inches='tight')
    plt.close()
    print(f"Saved: {output_filename}")


# ---------------------------------------------------------------------------
# Render both versions
# ---------------------------------------------------------------------------
render_heatmap(master, "heatmap.png")

master_sorted = master.sort_values("_installs_raw", ascending=False)
render_heatmap(master_sorted, "heatmap_s.png", title_suffix=" — sorted by installs")

# Persist translation cache
with open(CACHE_FILE, "w", encoding="utf-8") as f:
    json.dump(translation_cache, f, ensure_ascii=False, indent=2)
