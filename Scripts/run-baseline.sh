#!/usr/bin/env bash
# Phase 0 HTTP baseline: Nestwift SpikeHello vs Hummingbird vs Vapor.
# Requires: swift, oha (https://github.com/hatoo/oha)
set -euo pipefail
export LC_ALL=C
export LANG=C

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/docs/specs/baselines"
RAW_JSON="$OUT_DIR/phase-0-raw.json"
MD="$OUT_DIR/phase-0.md"
DURATION="${DURATION:-15s}"
CONNECTIONS="${CONNECTIONS:-50}"
RUNS="${RUNS:-3}"
URL_PATH="/hello"

mkdir -p "$OUT_DIR"

if ! command -v oha >/dev/null 2>&1; then
  echo "error: oha not found. Install with: brew install oha" >&2
  exit 1
fi

swift_version="$(swift --version 2>&1 | head -n 1)"
uname_s="$(uname -s)"
uname_m="$(uname -m)"
hostname_s="$(hostname -s 2>/dev/null || hostname)"

run_oha() {
  local url="$1"
  oha -z "$DURATION" -c "$CONNECTIONS" --no-tui --output-format json "$url"
}

median() {
  # Read floats from stdin, print median.
  sort -n | awk '{ a[NR]=$1 } END { if (NR==0) print 0; else if (NR%2) print a[(NR+1)/2]; else print (a[NR/2]+a[NR/2+1])/2 }'
}

extract_rps() {
  python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("rps", d.get("requests",{}).get("rate", 0)))' 2>/dev/null \
    || python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["statusCode"] and d.get("rps",0))'
}

# oha JSON fields vary by version; normalize with python.
parse_oha() {
  python3 - "$@" <<'PY'
import json, sys
raw = sys.stdin.read()
d = json.loads(raw)
# Prefer top-level keys used by recent oha
rps = d.get("rps")
if rps is None:
    rps = d.get("requests", {}).get("average") or d.get("requests", {}).get("rate") or 0
latency = d.get("latency") or d.get("latencyPercentiles") or {}
def pct(name, *alts):
    if isinstance(latency, dict):
        for k in (name, *alts):
            if k in latency:
                v = latency[k]
                # durations may be in seconds or nested
                if isinstance(v, dict) and "secs" in v:
                    return v["secs"] * 1000 + v.get("nanos", 0) / 1e6
                return float(v) * (1000 if float(v) < 10 else 1)
    return 0.0
p50 = pct("p50", "p50", "median")
p99 = pct("p99", "p99")
# Newer oha: latencyPercentiles as array or keys like "p50"
if p50 == 0 and "latencyPercentiles" in d:
    lp = d["latencyPercentiles"]
    if isinstance(lp, dict):
        p50 = float(lp.get("p50", 0)) * 1000
        p99 = float(lp.get("p99", 0)) * 1000
success = d.get("success_rate") or d.get("status_code_distribution", {}).get("200")
print(f"{rps} {p50} {p99}")
print(raw, file=sys.stderr)
PY
}

bench_target() {
  local name="$1"
  local port="$2"
  local start_cmd="$3"
  local cwd="$4"

  echo "==> Building/starting $name on :$port" >&2
  # Run in its own process group so cleanup can signal the whole tree.
  set +m
  (
    cd "$cwd"
    exec bash -c "$start_cmd"
  ) &
  local pid=$!
  cleanup() {
    # Prefer graceful stop (SpikeHello handles SIGTERM), then force.
    kill "$pid" 2>/dev/null || true
    sleep 0.5
    kill -9 "$pid" 2>/dev/null || true
    pkill -9 -P "$pid" 2>/dev/null || true
    case "$name" in
      nestwift) pkill -9 -f '[.]build/release/SpikeHello' 2>/dev/null || true ;;
      hummingbird) pkill -9 -f '[.]build/release/HummingbirdHello' 2>/dev/null || true ;;
      vapor) pkill -9 -f '[.]build/release/VaporHello' 2>/dev/null || true ;;
    esac
    wait "$pid" 2>/dev/null || true
  }
  trap cleanup EXIT

  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    if curl -sf "http://127.0.0.1:${port}${URL_PATH}" >/dev/null; then
      break
    fi
    sleep 0.5
  done
  curl -sf "http://127.0.0.1:${port}${URL_PATH}" >/dev/null

  # warmup
  oha -z 3s -c "$CONNECTIONS" --no-tui --output-format quiet "http://127.0.0.1:${port}${URL_PATH}" >/dev/null

  local rps_list=()
  local p50_list=()
  local p99_list=()
  local last_raw=""
  for ((i=1; i<=RUNS; i++)); do
    echo "  run $i/$RUNS" >&2
    local raw
    raw="$(run_oha "http://127.0.0.1:${port}${URL_PATH}")"
    last_raw="$raw"
    local parsed
    parsed="$(printf '%s' "$raw" | python3 -c '
import json,sys
d=json.load(sys.stdin)
summary=d.get("summary") or {}
rps=summary.get("requestsPerSec")
if rps is None:
    rps_obj=d.get("rps")
    if isinstance(rps_obj, dict):
        rps=rps_obj.get("mean") or 0
    elif isinstance(rps_obj, (int, float)):
        rps=rps_obj
    else:
        rps=0
lat=d.get("latencyPercentiles") or {}
def ms(key):
    v=lat.get(key)
    if v is None:
        return 0.0
    return float(v) * 1000.0
print(rps, ms("p50"), ms("p99"))
')"
    rps_list+=("$(echo "$parsed" | awk '{print $1}')")
    p50_list+=("$(echo "$parsed" | awk '{print $2}')")
    p99_list+=("$(echo "$parsed" | awk '{print $3}')")
  done

  local med_rps med_p50 med_p99
  med_rps="$(printf '%s\n' "${rps_list[@]}" | median)"
  med_p50="$(printf '%s\n' "${p50_list[@]}" | median)"
  med_p99="$(printf '%s\n' "${p99_list[@]}" | median)"

  cleanup
  trap - EXIT

  python3 - "$name" "$port" "$med_rps" "$med_p50" "$med_p99" "$last_raw" <<'PY'
import json,sys
name, port, rps, p50, p99, raw = sys.argv[1:7]
entry = {
  "name": name,
  "port": int(port),
  "median_rps": float(rps),
  "median_p50_ms": float(p50),
  "median_p99_ms": float(p99),
  "last_run": json.loads(raw),
}
print(json.dumps(entry))
PY
}

echo "Collecting baselines (duration=$DURATION connections=$CONNECTIONS runs=$RUNS)" >&2

results=()
echo "==> Compiling release binaries" >&2
(cd "$ROOT" && swift build -c release --product SpikeHello)
(cd "$ROOT/Benchmarks/competitors/hummingbird-hello" && swift build -c release --product HummingbirdHello) || true
(cd "$ROOT/Benchmarks/competitors/vapor-hello" && swift build -c release --product VaporHello) || true

results+=("$(bench_target "nestwift" 18080 \
  "PORT=18080 \"$ROOT/.build/release/SpikeHello\"" \
  "$ROOT")")

if results_hb="$(bench_target "hummingbird" 18081 \
  "PORT=18081 \"$ROOT/Benchmarks/competitors/hummingbird-hello/.build/release/HummingbirdHello\"" \
  "$ROOT/Benchmarks/competitors/hummingbird-hello" 2>/tmp/nestwift-hb-baseline.err)"; then
  results+=("$results_hb")
else
  echo "warn: hummingbird baseline failed; see /tmp/nestwift-hb-baseline.err" >&2
fi

if results_vp="$(bench_target "vapor" 18082 \
  "PORT=18082 \"$ROOT/Benchmarks/competitors/vapor-hello/.build/release/VaporHello\"" \
  "$ROOT/Benchmarks/competitors/vapor-hello" 2>/tmp/nestwift-vapor-baseline.err)"; then
  results+=("$results_vp")
else
  echo "warn: vapor baseline failed; see /tmp/nestwift-vapor-baseline.err" >&2
fi

python3 - "$RAW_JSON" "$MD" "$swift_version" "$uname_s" "$uname_m" "$hostname_s" "$DURATION" "$CONNECTIONS" "$RUNS" "${results[@]}" <<'PY'
import json, sys, datetime
out_json, out_md = sys.argv[1], sys.argv[2]
meta = {
  "captured_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
  "swift": sys.argv[3],
  "os": sys.argv[4],
  "arch": sys.argv[5],
  "host": sys.argv[6],
  "oha": {
    "duration": sys.argv[7],
    "connections": int(sys.argv[8]),
    "runs": int(sys.argv[9]),
    "path": "/hello",
  },
  "results": [json.loads(x) for x in sys.argv[10:]],
}
with open(out_json, "w") as f:
    json.dump(meta, f, indent=2)
    f.write("\n")

lines = [
  "# Phase 0 baseline",
  "",
  f"- Captured: `{meta['captured_at']}`",
  f"- Host: `{meta['host']}` ({meta['os']}/{meta['arch']})",
  f"- Swift: `{meta['swift']}`",
  f"- Load: oha `-z {meta['oha']['duration']} -c {meta['oha']['connections']}` on `GET /hello` (median of {meta['oha']['runs']} runs after warmup)",
  "",
  "| Framework | req/s (median) | p50 (ms) | p99 (ms) |",
  "| --------- | -------------: | -------: | -------: |",
]
for r in meta["results"]:
    lines.append(
        f"| {r['name']} | {r['median_rps']:.0f} | {r['median_p50_ms']:.3f} | {r['median_p99_ms']:.3f} |"
    )
lines += [
  "",
  "Raw oha payloads: [`phase-0-raw.json`](phase-0-raw.json).",
  "",
  "Reproduce:",
  "",
  "```bash",
  "./Scripts/run-baseline.sh",
  "```",
  "",
]
with open(out_md, "w") as f:
    f.write("\n".join(lines) + "\n")
print(f"Wrote {out_json} and {out_md}")
PY
