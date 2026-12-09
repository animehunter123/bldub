#!/usr/bin/env bash

# ============================================================
# Jupyter-to-Mapbox project generator
#
# Creates:
#   jupyter-to-mapbox/
#
# Usage:
#   chmod +x generate-jupyter-to-mapbox.sh
#   ./generate-jupyter-to-mapbox.sh
#
# ============================================================

set +e

PROJECT="jupyter-to-mapbox"

echo
echo "============================================================"
echo " Generating ${PROJECT}"
echo "============================================================"
echo

mkdir -p "$PROJECT"/{docker,notebooks,data}

cd "$PROJECT" || exit 1

# ============================================================
# Dockerfile
# ============================================================

cat > Dockerfile <<'DOCKERFILE'
FROM python:3.11-slim-bookworm

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONUNBUFFERED=1
ENV PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /workspace

# ------------------------------------------------------------
# Native GIS / geospatial dependencies
# ------------------------------------------------------------

RUN apt-get update || echo "WARNING: apt update failed"

RUN apt-get install -y --no-install-recommends \
    bash \
    build-essential \
    gcc \
    g++ \
    make \
    cmake \
    pkg-config \
    git \
    curl \
    wget \
    ca-certificates \
    gnupg \
    unzip \
    zip \
    nano \
    vim \
    less \
    procps \
    iputils-ping \
    net-tools \
    libgdal-dev \
    gdal-bin \
    libproj-dev \
    proj-data \
    proj-bin \
    libgeos-dev \
    libspatialindex-dev \
    libspatialite-dev \
    libsqlite3-dev \
    libpq-dev \
    libffi-dev \
    libssl-dev \
    libxml2-dev \
    libxslt1-dev \
    libfreetype6-dev \
    libpng-dev \
    libjpeg62-turbo-dev \
    libopenblas-dev \
    liblapack-dev \
    libgl1 \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender1 \
    fonts-dejavu \
    fonts-liberation \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    || echo "WARNING: Some native packages failed to install"

# ------------------------------------------------------------
# Python tooling
# ------------------------------------------------------------

RUN python -m pip install --upgrade \
    pip setuptools wheel \
    || echo "WARNING: pip tooling upgrade failed"

# ------------------------------------------------------------
# Install GDAL Python bindings matching system GDAL
# ------------------------------------------------------------

RUN GDAL_VERSION="$(gdal-config --version 2>/dev/null)" \
    && echo "System GDAL version: ${GDAL_VERSION}" \
    && python -m pip install --prefer-binary "GDAL==${GDAL_VERSION}" \
    || echo "WARNING: Matching Python GDAL installation failed"

# ------------------------------------------------------------
# Install Python packages individually.
# One failed package must NOT stop the remaining packages.
# ------------------------------------------------------------

COPY requirements.txt /workspace/requirements.txt
COPY install-python-packages.sh /usr/local/bin/install-python-packages.sh

RUN chmod +x /usr/local/bin/install-python-packages.sh \
    && /usr/local/bin/install-python-packages.sh \
    || echo "WARNING: Package installer returned an error"

# ------------------------------------------------------------
# Jupyter startup
# ------------------------------------------------------------

COPY docker/start-jupyter.sh /usr/local/bin/start-jupyter.sh
RUN chmod +x /usr/local/bin/start-jupyter.sh

EXPOSE 8888

CMD ["/usr/local/bin/start-jupyter.sh"]
DOCKERFILE

# ============================================================
# Python requirements
# ============================================================

cat > requirements.txt <<'REQUIREMENTS'
# ------------------------------------------------------------
# Core scientific Python
# ------------------------------------------------------------

numpy
pandas
polars
scipy
sympy
statsmodels
scikit-learn
pyarrow
fastparquet
openpyxl
xlsxwriter

# ------------------------------------------------------------
# Jupyter environment
# ------------------------------------------------------------

jupyter
jupyterlab
notebook
ipywidgets
ipyleaflet
jupyterlab_widgets
jupyter-server-proxy
jupyterlab-git
nbclassic
voila

# ------------------------------------------------------------
# GIS / geospatial foundations
# ------------------------------------------------------------

shapely
pyproj
fiona
geopandas
rasterio
rioxarray
xarray
netcdf4
h5netcdf
zarr
gdal
cartopy
geopy
geojson
geoalchemy2
geoarrow-pyarrow
mercantile
morecantile
xyzservices
mapclassify
mapchete
rio-cogeo
rio-tiler
rio-viz
rio-stac
pystac
pystac-client
stackstac
planetary-computer
odc-stac
exactextract
whitebox
whiteboxgui

# ------------------------------------------------------------
# Map tiles / tile services / formats
# ------------------------------------------------------------

pmtiles
mbtiles
tippecanoe
vt2geojson
mapbox-vector-tile
mapboxgl
maplibre
maplibre-tile
contextily
xyzservices
titiler
cogeo-mosaic
mosaicjson

# ------------------------------------------------------------
# Interactive mapping
# ------------------------------------------------------------

leafmap
geemap
folium
branca
ipyleaflet
ipyvtklink
pydeck
pydeck-carto
lonboard
keplergl
geoviews
hvplot
holoviews
panel
datashader
spatialpandas
geoplot
plotly
bokeh

# ------------------------------------------------------------
# Mapping / visualization helpers
# ------------------------------------------------------------

matplotlib
seaborn
plotly-express
altair
vega-datasets
colorcet
palettable
cmocean
adjustText
contextily

# ------------------------------------------------------------
# OpenStreetMap / routing / network analysis
# ------------------------------------------------------------

osmnx
networkx
momepy
libpysal
esda
h3
s2sphere
movingpandas
xyzservices

# ------------------------------------------------------------
# Data science / larger datasets
# ------------------------------------------------------------

dask
dask-geopandas
distributed
duckdb
vaex
vaex-core
fsspec
s3fs
gcsfs
adlfs
deltalake
polars
pyarrow
fastparquet
spatialpandas

# ------------------------------------------------------------
# Web applications / dashboards
# ------------------------------------------------------------

streamlit
shiny
solara
gradio
dash
panel
voila

# ------------------------------------------------------------
# Databases / cloud / APIs
# ------------------------------------------------------------

sqlalchemy
psycopg2-binary
asyncpg
pymysql
redis
requests
httpx
aiohttp
boto3
s3fs
azure-storage-blob
google-cloud-storage

# ------------------------------------------------------------
# Point clouds / 3D / scientific formats
# ------------------------------------------------------------

laspy
lazrs
pyvista
vtk
trimesh
py3dtiles
open3d

# ------------------------------------------------------------
# CARTO
# ------------------------------------------------------------

carto
carto-auth

# ------------------------------------------------------------
# Additional packages from requested list
# ------------------------------------------------------------

supermorecado
REQUIREMENTS

# ============================================================
# Best-effort package installer
# ============================================================

cat > install-python-packages.sh <<'INSTALLER'
#!/usr/bin/env bash

# Do not use set -e.
# A failed package must not stop the remaining installations.

REQUIREMENTS_FILE="/workspace/requirements.txt"
LOG_FILE="/opt/install-python-packages.log"

mkdir -p /opt
touch "$LOG_FILE"

SUCCESS=0
FAILED=0
SKIPPED=0

echo
echo "============================================================"
echo " Installing Python packages individually"
echo "============================================================"
echo

while IFS= read -r PACKAGE || [ -n "$PACKAGE" ]; do

    PACKAGE="$(echo "$PACKAGE" | sed 's/[[:space:]]*#.*$//' | xargs)"

    if [ -z "$PACKAGE" ]; then
        continue
    fi

    echo
    echo "------------------------------------------------------------"
    echo "Installing: $PACKAGE"
    echo "------------------------------------------------------------"

    if python -m pip install --prefer-binary "$PACKAGE" >> "$LOG_FILE" 2>&1; then
        echo "SUCCESS: $PACKAGE"
        SUCCESS=$((SUCCESS + 1))
    else
        echo "FAILED:  $PACKAGE"
        FAILED=$((FAILED + 1))
        echo "FAILED: $PACKAGE" >> "$LOG_FILE"
    fi

done < "$REQUIREMENTS_FILE"

echo
echo "============================================================"
echo " Python package installation summary"
echo "============================================================"
echo "Successful: $SUCCESS"
echo "Failed:     $FAILED"
echo "Skipped:    $SKIPPED"
echo
echo "Full installation log:"
echo "$LOG_FILE"
echo "============================================================"

# Always return success so Docker can continue.
exit 0
INSTALLER

# ============================================================
# Jupyter startup script
# ============================================================

cat > docker/start-jupyter.sh <<'STARTJUPYTER'
#!/usr/bin/env bash

# Best-effort startup. Do not use set -e.

PASSWORD="${JUPYTER_PASSWORD:-password}"
NOTEBOOK_DIR="${JUPYTER_NOTEBOOK_DIR:-/workspace/notebooks}"

mkdir -p "$NOTEBOOK_DIR"

echo
echo "============================================================"
echo " Starting JupyterLab"
echo "============================================================"
echo "Notebook directory: $NOTEBOOK_DIR"
echo "Port:               8888"
echo "Password:           configured"
echo "============================================================"
echo

HASH=""

HASH="$(PASSWORD_VALUE="$PASSWORD" python - <<'PY'
import os
try:
    from jupyter_server.auth import passwd
    print(passwd(os.environ.get("PASSWORD_VALUE", "password")))
except Exception as exc:
    print("")
    print("WARNING: Could not generate Jupyter password hash:", exc)
PY
)"

if [ -n "$HASH" ]; then
    exec jupyter lab \
        --ip=0.0.0.0 \
        --port=8888 \
        --no-browser \
        --allow-root \
        --ServerApp.root_dir="$NOTEBOOK_DIR" \
        --IdentityProvider.token='' \
        --PasswordIdentityProvider.hashed_password="$HASH"
else
    echo "WARNING: Starting Jupyter without a configured password."
    exec jupyter lab \
        --ip=0.0.0.0 \
        --port=8888 \
        --no-browser \
        --allow-root \
        --ServerApp.root_dir="$NOTEBOOK_DIR" \
        --IdentityProvider.token=''
fi
STARTJUPYTER

# ============================================================
# Docker Compose
# ============================================================

cat > docker-compose.yml <<'COMPOSE'
services:
  jupyter-to-mapbox:
    container_name: jupyter-to-mapbox
    image: jupyter-to-mapbox:latest

    build:
      context: .
      dockerfile: Dockerfile

    ports:
      - "8888:8888"

    environment:
      JUPYTER_PASSWORD: "${JUPYTER_PASSWORD:-password}"
      JUPYTER_NOTEBOOK_DIR: /workspace/notebooks
      TZ: Asia/Tokyo
      PYTHONUNBUFFERED: "1"

    volumes:
      - ./notebooks:/workspace/notebooks
      - ./data:/workspace/data

    shm_size: "2gb"

    restart: unless-stopped
COMPOSE

# ============================================================
# Docker ignore
# ============================================================

cat > .dockerignore <<'DOCKERIGNORE'
.git
.gitignore
.venv
__pycache__
*.pyc
.ipynb_checkpoints
data
notebooks
*.tar
*.tar.gz
*.tar.bz2
DOCKERIGNORE

# ============================================================
# Development script
# ============================================================

cat > dev.sh <<'DEV'
#!/usr/bin/env bash

# Best-effort development launcher.
# Intentionally no set -e or pipefail.

cd "$(dirname "$0")" || exit 1

echo
echo "============================================================"
echo " Jupyter-to-Mapbox"
echo "============================================================"
echo
echo "Starting Docker Compose..."
echo "Jupyter URL: http://localhost:8888"
echo "Password:    ${JUPYTER_PASSWORD:-password}"
echo

docker compose up --build

STATUS=$?

echo
echo "============================================================"
echo " Docker Compose stopped (exit code: $STATUS)"
echo "============================================================"

docker compose ps

echo
echo "If the container failed, inspect logs with:"
echo "  docker compose logs --tail=100"
echo

exit 0
DEV

# ============================================================
# Container build/export script
# ============================================================

cat > Dockerfile_BuildContainer_from_cwd.sh <<'EXPORT'
#!/usr/bin/env bash

# Best-effort build and export.
# Intentionally no set -e or pipefail.

cd "$(dirname "$0")" || exit 1

PROJECT_NAME="jupyter-to-mapbox"
IMAGE_NAME="jupyter-to-mapbox:latest"
OUTPUT_DIR="/tmp"

DATE="$(date +%Y%m%d-%H%M%S)"

IMAGE_FILE="${OUTPUT_DIR}/${PROJECT_NAME}-${DATE}.tar.bz2"
SOURCE_FILE="${OUTPUT_DIR}/${PROJECT_NAME}-source-${DATE}.tar.gz"
NOTES_FILE="${OUTPUT_DIR}/${PROJECT_NAME}-deployment-${DATE}.txt"

echo
echo "============================================================"
echo " Building ${IMAGE_NAME}"
echo "============================================================"
echo

docker build -t "$IMAGE_NAME" .

BUILD_STATUS=$?

if [ "$BUILD_STATUS" -eq 0 ]; then
    echo
    echo "Docker build completed."
else
    echo
    echo "WARNING: Docker build returned exit code $BUILD_STATUS"
fi

# ------------------------------------------------------------
# Export Docker image if it exists
# ------------------------------------------------------------

if docker image inspect "$IMAGE_NAME" >/dev/null 2>&1; then

    echo
    echo "Exporting Docker image..."
    echo "Output: $IMAGE_FILE"

    docker save "$IMAGE_NAME" | bzip2 -c > "$IMAGE_FILE"

    if [ -s "$IMAGE_FILE" ]; then
        echo "Image export completed."
    else
        echo "WARNING: Image export failed or produced an empty file."
    fi

else
    echo
    echo "WARNING: Docker image does not exist. Skipping image export."
fi

# ------------------------------------------------------------
# Export project source
# ------------------------------------------------------------

echo
echo "Creating source archive..."
echo "Output: $SOURCE_FILE"

tar \
    --exclude='./.git' \
    --exclude='./.venv' \
    --exclude='./__pycache__' \
    --exclude='./.ipynb_checkpoints' \
    --exclude='./data/cache' \
    -czf "$SOURCE_FILE" .

if [ -s "$SOURCE_FILE" ]; then
    echo "Source archive completed."
else
    echo "WARNING: Source archive failed."
fi

# ------------------------------------------------------------
# Deployment notes
# ------------------------------------------------------------

cat > "$NOTES_FILE" <<NOTES
Jupyter-to-Mapbox deployment
Generated: $DATE

Docker image:
$IMAGE_FILE

Source archive:
$SOURCE_FILE

Image name:
$IMAGE_NAME

Start:
docker compose up -d

Stop:
docker compose down

Logs:
docker compose logs -f

Jupyter:
http://YOUR_SERVER_IP:8888

Default password:
password

Change the password using:
JUPYTER_PASSWORD=your-password docker compose up -d

Map tile URL used in examples:
http://YOUR_TILE_SERVER:5001/osm/{z}/{x}/{y}.png

The Python package installer is best-effort.
Packages that fail are logged inside the container at:
/opt/install-python-packages.log
NOTES

echo
echo "============================================================"
echo " Export results"
echo "============================================================"

ls -lh "$IMAGE_FILE" "$SOURCE_FILE" "$NOTES_FILE" 2>/dev/null

echo
echo "Deployment notes:"
echo "$NOTES_FILE"

echo
echo "Finished. Build exit code: $BUILD_STATUS"
echo

exit 0
EXPORT

# ============================================================
# Notebook generator
# ============================================================

cat > create-notebooks.py <<'PYTHON'
#!/usr/bin/env python3

import json
from pathlib import Path

OUT = Path("notebooks")
OUT.mkdir(parents=True, exist_ok=True)

TILE_URL = "http://YOUR_TILE_SERVER:5001/osm/{z}/{x}/{y}.png"

def markdown(text):
    return {
        "cell_type": "markdown",
        "metadata": {},
        "source": text.splitlines(True),
    }

def code(text):
    return {
        "cell_type": "code",
        "execution_count": None,
        "metadata": {},
        "outputs": [],
        "source": text.splitlines(True),
    }

def notebook(name, description, cells):
    data = {
        "cells": [
            markdown("# " + name + "\n\n" + description),
            markdown(
                "## Tile server configuration\n\n"
                "Change the URL below to match your Mapbox Proxy GL server. "
                "The examples use the `/osm/{z}/{x}/{y}.png` endpoint."
            ),
            code(f'TILE_URL = "{TILE_URL}"'),
            *cells,
        ],
        "metadata": {
            "kernelspec": {
                "display_name": "Python 3",
                "language": "python",
                "name": "python3",
            },
            "language_info": {
                "name": "python",
                "version": "3.11",
            },
        },
        "nbformat": 4,
        "nbformat_minor": 5,
    }

    path = OUT / name.lower().replace(" ", "-") 
    path = path.with_suffix(".ipynb")
    path.write_text(json.dumps(data, indent=2), encoding="utf-8")
    print("Created:", path)

# ------------------------------------------------------------
# 01 - Leafmap
# ------------------------------------------------------------

notebook(
    "01 Leafmap",
    "Interactive mapping with leafmap and your own raster tile endpoint.",
    [
        markdown("## Create a map"),
        code("""
import leafmap

m = leafmap.Map(
    center=[35.6812, 139.7671],
    zoom=10
)

m.add_tile_layer(
    url=TILE_URL,
    name="Mapbox Proxy OSM",
    attribution="Map tiles"
)

m
"""),
    ],
)

# ------------------------------------------------------------
# 02 - ipyleaflet
# ------------------------------------------------------------

notebook(
    "02 Ipyleaflet",
    "Build interactive Jupyter maps using ipyleaflet.",
    [
        markdown("## Add a custom tile layer"),
        code("""
from ipyleaflet import Map, TileLayer

m = Map(
    center=(35.6812, 139.7671),
    zoom=10
)

tiles = TileLayer(
    url=TILE_URL,
    name="Mapbox Proxy OSM",
    attribution="Map tiles"
)

m.add(tiles)
m
"""),
    ],
)

# ------------------------------------------------------------
# 03 - Contextily and GeoPandas
# ------------------------------------------------------------

notebook(
    "03 Contextily Geopandas",
    "Use GeoPandas for spatial data and Contextily for basemap tiles.",
    [
        markdown("## Create a GeoDataFrame and plot it"),
        code("""
import geopandas as gpd
import matplotlib.pyplot as plt
import contextily as ctx
from shapely.geometry import Point

points = gpd.GeoDataFrame(
    {"name": ["Tokyo Station"]},
    geometry=[Point(139.7671, 35.6812)],
    crs="EPSG:4326"
)

points_3857 = points.to_crs(epsg=3857)

ax = points_3857.plot(
    figsize=(12, 10),
    color="red",
    markersize=80,
    alpha=0.9
)

ctx.add_basemap(
    ax,
    source=TILE_URL,
    attribution="Mapbox Proxy"
)

ax.set_axis_off()
plt.show()
"""),
    ],
)

# ------------------------------------------------------------
# 04 - Folium
# ------------------------------------------------------------

notebook(
    "04 Folium",
    "Create Leaflet maps with Folium and a custom tile server.",
    [
        markdown("## Create a Folium map"),
        code("""
import folium

m = folium.Map(
    location=[35.6812, 139.7671],
    zoom_start=10,
    tiles=None
)

folium.TileLayer(
    tiles=TILE_URL,
    attr="Mapbox Proxy",
    name="Mapbox Proxy OSM",
    overlay=False,
    control=True
).add_to(m)

folium.Marker(
    [35.6812, 139.7671],
    tooltip="Tokyo Station"
).add_to(m)

folium.LayerControl().add_to(m)
m
"""),
    ],
)

# ------------------------------------------------------------
# 05 - MapLibre
# ------------------------------------------------------------

notebook(
    "05 MapLibre",
    "A MapLibre-style raster basemap example. This notebook demonstrates "
    "the style JSON structure used by MapLibre GL.",
    [
        markdown(
            "## MapLibre raster style\n\n"
            "This cell creates a MapLibre style definition referencing "
            "your tile endpoint. It is useful as a starting point for "
            "a MapLibre frontend or a compatible notebook widget."
        ),
        code("""
import json
from IPython.display import display, JSON

style = {
    "version": 8,
    "sources": {
        "proxy-tiles": {
            "type": "raster",
            "tiles": [TILE_URL],
            "tileSize": 256,
            "attribution": "Mapbox Proxy"
        }
    },
    "layers": [
        {
            "id": "proxy-tiles",
            "type": "raster",
            "source": "proxy-tiles",
            "minzoom": 0,
            "maxzoom": 22
        }
    ]
}

display(JSON(style))
"""),
        markdown(
            "For a live MapLibre map, serve this style JSON from a web "
            "application that includes MapLibre GL JS, or use a notebook "
            "widget compatible with your installed MapLibre package."
        ),
    ],
)

# ------------------------------------------------------------
# 06 - PyDeck
# ------------------------------------------------------------

notebook(
    "06 PyDeck",
    "Use PyDeck to build interactive deck.gl visualizations.",
    [
        markdown("## Display a custom tile layer"),
        code("""
import pydeck as pdk

layer = pdk.Layer(
    "TileLayer",
    data=TILE_URL,
    min_zoom=0,
    max_zoom=22,
    tile_size=256
)

view_state = pdk.ViewState(
    latitude=35.6812,
    longitude=139.7671,
    zoom=10,
    pitch=0
)

deck = pdk.Deck(
    layers=[layer],
    initial_view_state=view_state,
    map_style=None
)

deck
"""),
    ],
)

# ------------------------------------------------------------
# 07 - Lonboard
# ------------------------------------------------------------

notebook(
    "07 Lonboard",
    "Explore large geospatial datasets with Lonboard. This starter "
    "notebook checks the installed package and prepares a GeoPandas layer.",
    [
        markdown("## Prepare geospatial data"),
        code("""
import geopandas as gpd
from shapely.geometry import Point

points = gpd.GeoDataFrame(
    {"name": ["Tokyo", "Yokohama", "Saitama"]},
    geometry=[
        Point(139.7671, 35.6812),
        Point(139.6380, 35.4437),
        Point(139.6489, 35.8617)
    ],
    crs="EPSG:4326"
)

points
"""),
        markdown(
            "## Lonboard map\n\n"
            "Lonboard's API can vary between releases. The following "
            "cell attempts to create a map using the installed version."
        ),
        code("""
try:
    from lonboard import Map, ScatterplotLayer

    layer = ScatterplotLayer.from_geopandas(points)
    m = Map(layers=[layer])
    m

except Exception as exc:
    print("Lonboard example needs adjustment for this installed version:")
    print(type(exc).__name__, exc)
"""),
    ],
)

# ------------------------------------------------------------
# 08 - GeoViews
# ------------------------------------------------------------

notebook(
    "08 Geoviews",
    "Use GeoViews and HoloViews for geographic data visualization.",
    [
        markdown("## Create a geographic point layer"),
        code("""
import geoviews as gv
import geoviews.feature as gf
import holoviews as hv
import pandas as pd

gv.extension("bokeh")

data = pd.DataFrame({
    "longitude": [139.7671, 139.6380, 139.6489],
    "latitude": [35.6812, 35.4437, 35.8617],
    "name": ["Tokyo", "Yokohama", "Saitama"]
})

points = gv.Points(
    data,
    kdims=["longitude", "latitude"],
    vdims=["name"]
).opts(
    size=10,
    tools=["hover"],
    width=900,
    height=600
)

points
"""),
        markdown(
            "## Optional geographic context\n\n"
            "GeoViews can also display geographic features and tile "
            "sources. Check the installed GeoViews tile-source API "
            "before configuring a custom XYZ tile source."
        ),
        code("""
gf.coastline.opts(
    width=900,
    height=600
)
"""),
    ],
)

print()
print("Notebook generation complete.")
PYTHON

# ============================================================
# Run notebook generator
# ============================================================

echo
echo "Generating example notebooks..."

python3 create-notebooks.py

if [ "$?" -ne 0 ]; then
    echo "WARNING: Notebook generation failed."
    echo "You can run it later with: python3 create-notebooks.py"
fi

# ============================================================
# README
# ============================================================

cat > README.md <<'README'
# Jupyter-to-Mapbox

A Docker-based geospatial Python and JupyterLab environment.

## Start

```bash
chmod +x dev.sh
./dev.sh
```

Open:

http://localhost:8888

Default password:

```text
password
```

Change the password:

```bash
JUPYTER_PASSWORD='your-password' docker compose up --build
```

## Stop

```bash
docker compose down
```

## Logs

```bash
docker compose logs -f
```

## Included examples

| Notebook | Library |
|---|---|
| 01-leafmap.ipynb | Leafmap |
| 02-ipyleaflet.ipynb | ipyleaflet |
| 03-contextily-geopandas.ipynb | Contextily + GeoPandas |
| 04-folium.ipynb | Folium |
| 05-maplibre.ipynb | MapLibre style JSON |
| 06-pydeck.ipynb | PyDeck |
| 07-lonboard.ipynb | Lonboard |
| 08-geoviews.ipynb | GeoViews |

## Map tile URL

The examples currently use:

```text
http://YOUR_TILE_SERVER:5001/osm/{z}/{x}/{y}.png
```

Replace `YOUR_TILE_SERVER` with the hostname or IP address of your
Mapbox Proxy GL server.

If your tile server uses a different endpoint, update the `TILE_URL`
variable in the notebooks.

## Package installation

Python packages are installed one at a time.

A failed package does not stop the remaining installations.

The installer log is:

```text
/opt/install-python-packages.log
```

To inspect it:

```bash
docker exec -it jupyter-to-mapbox \
  bash -c 'cat /opt/install-python-packages.log'
```

Some packages may fail because of Python version compatibility,
native dependencies, or unavailable wheels. The rest of the environment
will still be installed where possible.

## Build and export

```bash
./Dockerfile_BuildContainer_from_cwd.sh
```

The script attempts to create:

- Docker image archive
- Source archive
- Deployment notes

Files are written to `/tmp`.

## Persistent folders

```text
notebooks/    Jupyter notebooks
data/         Your datasets and working files
```

Both folders are mounted into the container.
README

# ============================================================
# Version
# ============================================================

cat > VERSION <<'VERSION'
1.0.0
VERSION

# ============================================================
# Make scripts executable
# ============================================================

chmod +x dev.sh
chmod +x Dockerfile_BuildContainer_from_cwd.sh
chmod +x install-python-packages.sh
chmod +x docker/start-jupyter.sh
chmod +x create-notebooks.py

# ============================================================
# Final output
# ============================================================

echo
echo "============================================================"
echo " Project generation complete"
echo "============================================================"
echo
echo "Project folder:"
pwd
echo
echo "Files:"
find . -maxdepth 2 -type f -print | sort
echo
echo "Next steps:"
echo
echo "  cd ${PROJECT}"
echo "  ./dev.sh"
echo
echo "Jupyter URL:"
echo "  http://localhost:8888"
echo
echo "Default password:"
echo "  password"
echo
echo "To build and export:"
echo "  ./Dockerfile_BuildContainer_from_cwd.sh"
echo
echo "============================================================"
