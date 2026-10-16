#!/usr/bin/env bash
set -euo pipefail

# Run this on the synthesis server after sourcing ~/.tool_setup.csh.
# It is read-only and writes a diagnostic bundle for review before Genus.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT="${1:-$ROOT/h3_asic/work/server_info_$STAMP}"
mkdir -p "$OUT"
exec > >(tee "$OUT/console.log") 2>&1

echo "H3 server diagnostic: $(date -Is)"
echo "host=$(hostname -f 2>/dev/null || hostname)"
echo "user=$(id -un)"
echo "pwd=$ROOT"
uname -a || true
printf '\n--- tools ---\n'
for tool in genus innovus voltus iverilog verilator; do
    printf '%-12s ' "$tool"
    command -v "$tool" 2>/dev/null || echo MISSING
done
genus -version 2>&1 | head -20 || true
printf '\n--- resources ---\n'
free -h || true
df -h "$ROOT" || true
nproc || true
printf '\n--- project ---\n'
test -f "$ROOT/h3_core/filelists/h3_core_rtl.f" && echo filelist=PASS || echo filelist=FAIL
test -f "$ROOT/h3_core/rtl/h3_soc_top.v" && echo top=PASS || echo top=FAIL
test -f "$ROOT/h3_asic/scripts/run_genus.tcl" && echo genus_script=PASS || echo genus_script=FAIL
test -f "$ROOT/h3_asic/constraints/h3_soc_top.sdc" && echo sdc=PASS || echo sdc=FAIL
printf '\n--- configured environment ---\n'
if [[ -f "$ROOT/h3_asic/config/h3_asic.env" ]]; then
    # Do not print secrets; this file should contain only paths and settings.
    sed -E 's#(PASSWORD|PASS|TOKEN|SECRET)=.*#\1=<redacted>#I' "$ROOT/h3_asic/config/h3_asic.env"
else
    echo "h3_asic/config/h3_asic.env is missing"
fi
printf '\n--- PDK paths ---\n'
if [[ -f "$ROOT/h3_asic/config/h3_asic.env" ]]; then
    # shellcheck disable=SC1090
    source "$ROOT/h3_asic/config/h3_asic.env"
    for v in H3_PDK_ROOT H3_LIB_SLOW H3_LIB_FAST H3_STD_LEF H3_CELL_LEF H3_QRC_TECH; do
        p="${!v:-}"
        if [[ -n "$p" && -e "$p" ]]; then echo "$v=PASS $p"; else echo "$v=FAIL ${p:-<unset>}"; fi
    done
fi
printf '\n--- source manifest ---\n'
find "$ROOT/h3_core/rtl" -maxdepth 1 -type f -name '*.v' -printf '%f\n' | sort | sha256sum || true
printf '\n--- recommended next command ---\n'
echo "source ~/.tool_setup.csh"
echo "source h3_asic/config/h3_asic.env"
echo "bash h3_asic/scripts/check_inputs.sh"
echo "genus -f h3_asic/scripts/run_genus.tcl"
echo "[PASS] diagnostic written to $OUT"
