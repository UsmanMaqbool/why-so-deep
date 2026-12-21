#!/usr/bin/env bash
# Fetch the authors' MAQBOOL PDL ground-truth files (post_computed_files/*_data.mat, ~33 MB)
# from the public "Download All Files" folder linked on https://usmanmaqbool.github.io/why-so-deep
# (HKUST OneDrive/SharePoint, anonymous link; no account needed).
# Usage: fetch_maqbool_data.sh <output dir>
set -euo pipefail
OUT="${1:?usage: fetch_maqbool_data.sh <output dir>}"
SHARE="https://hkustconnect-my.sharepoint.com/:f:/g/personal/mumbhutta_connect_ust_hk/EuFuBFc0azlFrO_XzHJtH1UBKN3uPbQwVyUN82OhEOvbKg"
SITE="https://hkustconnect-my.sharepoint.com/personal/mumbhutta_connect_ust_hk"
ROOT="/personal/mumbhutta_connect_ust_hk/Documents/Projects-Research/Publications/why-so-deep/maqbool-data"
FILES="vd16_tokyoTM_to_tokyoTM_512_50_data.mat vd16_tokyoTM_to_tokyoTM_4096_50_data.mat vd16_pitts30k_to_tokyoTM_512_50_data.mat vd16_pitts30k_to_tokyoTM_4096_50_data.mat"
mkdir -p "${OUT}/post_computed_files"
JAR="$(mktemp)"
trap 'rm -f "${JAR}"' EXIT
# Opening the share link sets the anonymous-guest FedAuth cookie used by the REST calls below.
curl -fsSL --retry 5 -c "${JAR}" -o /dev/null "${SHARE}"
for f in ${FILES}; do
    curl -fsSL --retry 5 -b "${JAR}" -o "${OUT}/post_computed_files/${f}" \
        "${SITE}/_api/web/GetFileByServerRelativeUrl('${ROOT}/post_computed_files/${f}')/\$value"
    head -c 6 "${OUT}/post_computed_files/${f}" | grep -q MATLAB || { echo "not a MAT file: ${f}" >&2; exit 1; }
done
ls -l "${OUT}/post_computed_files"
