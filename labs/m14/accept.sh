#!/usr/bin/env bash
# Helpers behind labs/m14/checks.json. Each subcommand reads cluster state or your files in labs/m14/results/ and prints one short line.
# They accept any correct solution: they test the SHAPE of the evidence (counts, alternation, both classes, the failure visible), never a
# specific number. Run from the repository root. Changes nothing.
set -uo pipefail
D="${M14_DIR:-labs/m14}"   # M14_DIR=labs/m14/sample points the checks at the worked sample
R="${D}/results"; [ -d "${D}/runs" ] && R="${D}/runs"   # the worked sample keeps its run files in runs/ (results/ folders are never published)
cnt() { ls $1 2>/dev/null | wc -l | tr -d ' '; }
case "${1:-}" in
  runs-routing)    echo "baseline=$(cnt "${R}/baseline-[0-9]*.json") improved=$(cnt "${R}/improved-[0-9]*.json")";;
  alternation-routing)
    for f in ${R}/baseline-[0-9]*.json ${R}/improved-[0-9]*.json; do [ -f "$f" ] && echo "$(jq -r '.finished_at // 0' "$f") $(basename "$f" | cut -c1)"; done \
      | sort -n | awk '{if (NR > 1 && $2 != p) s++; p = $2; if ($1 == 0) z = 1} END {if (NR == 0) print "switches=0 (no run files)"; else if (z) print "switches=0 (a run file has no finished_at: run it with labs/m7/run.sh)"; else print "switches=" s + 0}';;
  failures-routing)
    jq -s -r 'if length == 0 then "files=0 errors=-" else "files=\(length) errors=\(map(.errors) | add)" end' ${R}/baseline-[0-9]*.json ${R}/improved-[0-9]*.json 2>/dev/null || echo "files=0 errors=-";;
  policies-routing)
    A="$(jq -r '.router_config' ${R}/baseline-[0-9]*.json 2>/dev/null | sort -u | tr '\n' ' ')"; B="$(jq -r '.router_config' ${R}/improved-[0-9]*.json 2>/dev/null | sort -u | tr '\n' ' ')"
    if [ -n "${A}" ] && [ -n "${B}" ] && [ "${A}" != "${B}" ] && [ "$(echo "${A}" | wc -w | tr -d ' ')" = 1 ] && [ "$(echo "${B}" | wc -w | tr -d ' ')" = 1 ]; then echo "differ: ${A}vs ${B}"; else echo "not two policies (baseline: ${A:-none} improved: ${B:-none})"; fi;;
  runs-burst)      echo "off=$(cnt "${R}/burst-off-[0-9]*.jsonl") flow=$(cnt "${R}/burst-flow-[0-9]*.jsonl")";;
  alternation-burst)
    for f in ${R}/burst-off-[0-9]*.jsonl ${R}/burst-flow-[0-9]*.jsonl; do [ -f "$f" ] && echo "$(head -n 1 "$f" | jq -r '.start // 0') $(basename "$f" | cut -c7)"; done \
      | sort -n | awk '{if (NR > 1 && $2 != p) s++; p = $2} END {print "switches=" s + 0}';;
  classes-burst)
    for f in ${R}/burst-flow-[0-9]*.jsonl; do [ -f "$f" ] && jq -rs '[.[] | select(.cls != null and .warm == false) | .cls] | (index("chat") != null and index("agent") != null)' "$f"; done | sort | uniq -c | tr -s ' ' | tr '\n' ' ' | sed 's/^ //';;
  flow-signal)
    for f in ${R}/burst-flow-[0-9]*.jsonl; do [ -f "$f" ] && jq -rs '[.[] | select(.queue_ms != null)] | length > 0' "$f"; done | sort | uniq -c | tr -s ' ' | tr '\n' ' ' | sed 's/^ //';;
  protected-burst)
    jq -rs '[.[] | select(.cls != null and .warm == false)] as $r
      | ([$r[] | select(.cls == "chat" and .status != 200)] | length) as $cf
      | ([$r[] | select(.cls == "agent" and (.status == 429 or ((.queue_ms // 0) > 100)))] | length) as $ah
      | "chat_failed=\($cf) agents_held=\($ah)"' ${R}/burst-flow-[0-9]*.jsonl 2>/dev/null | awk '{split($1,a,"="); split($2,b,"="); cf += a[2]; ah += b[2]; n++} END {if (n == 0) print "chat_failed=- agents_held=0"; else print "chat_failed=" cf " agents_held=" ah}';;
  incident-run)
    N=0; BAD=0
    for f in ${R}/incident-[0-9]*.jsonl; do [ -f "$f" ] || continue; [ -s "${f%.jsonl}.event" ] || continue
      b="$(jq -rs '[.[] | select(.t != null and (.status != 200 or (.done | not)))] | length' "$f")"; N=$((N + 1)); [ "${b}" -ge 1 ] && BAD=$((BAD + 1)); done
    echo "runs=${N} with_failures=${BAD}";;
  incident-note)
    NOTE="${D}/incident-note.md"
    [ -f "${NOTE}" ] || { echo "no incident-note.md in ${D}"; exit 0; }
    for f in ${R}/incident-[0-9]*.jsonl; do [ -f "$f" ] || continue; [ -s "${f%.jsonl}.event" ] || continue
      POD="$(sed -n 's/^pod //p' "${f%.jsonl}.event.log" | head -n 1)"; [ -n "${POD}" ] || continue
      NUMS="$(jq -rs '[.[] | select(.t != null)] as $r | ([$r[] | select(.status == 200 and (.done | not))] | length) as $cut | ([$r[] | select(.status != 200)] | length) as $err | [($cut + $err), $cut, $err, ($r | length)] | map(select(. > 0)) | unique | .[]' "$f")"
      grep -q -F "${POD}" "${NOTE}" || continue
      for n in ${NUMS}; do grep -q -E "(^|[^0-9.])${n}([^0-9.]|$)" "${NOTE}" && { echo "ok: names ${POD} and quotes ${n} from $(basename "$f")"; exit 0; }; done
    done
    echo "the note must name the pod that was hit and quote a request count from the run file (failed, cut, errors or sent)";;
  note-clean)
    NOTE="${D}/incident-note.md"; [ -f "${NOTE}" ] || { echo "missing"; exit 0; }
    echo "placeholders=$(grep -c -E '<<|>>' "${NOTE}") sections=$(grep -c -i -E '^## (impact|timeline|cause)' "${NOTE}") simulated=$(grep -o -i simulated "${NOTE}" | wc -l | tr -d ' ')";;
  report-sections)
    F="${D}/report.md"; [ -f "${F}" ] || { echo "missing: report.md"; exit 0; }
    M=""; for kw in Summary Baseline "Routing change" "Traffic classes" Incident "Production assumptions" "not tested"; do grep -q -i -E "^##.*${kw}" "${F}" || M="${M}${kw}; "; done
    [ -z "${M}" ] && echo "all sections present" || echo "missing sections: ${M}";;
  report-clean)
    F="${D}/report.md"; [ -f "${F}" ] || { echo "missing"; exit 0; }
    echo "placeholders=$(grep -c -E '<<|>>' "${F}") words=$(wc -w < "${F}" | tr -d ' ')";;
  report-simulated)
    F="${D}/report.md"; [ -f "${F}" ] || { echo "simulated=0"; exit 0; }
    echo "simulated=$(grep -o -i simulated "${F}" | wc -l | tr -d ' ')";;
  report-ranges)
    F="${D}/report.md"; [ -f "${F}" ] || { echo "ranges=0"; exit 0; }
    echo "ranges=$(grep -o -E '[0-9]+(\.[0-9]+)?[[:space:]]*(-|–|to)[[:space:]]*[0-9]+(\.[0-9]+)?' "${F}" | wc -l | tr -d ' ')";;
  report-screenshot)
    F="${D}/report.md"; [ -f "${F}" ] || { echo "no report"; exit 0; }
    for p in $(grep -o -E '[A-Za-z0-9_./-]+\.(png|jpg|jpeg)' "${F}" | sort -u); do
      for c in "${p}" "${D}/${p}" "${R}/${p}" "${R}/$(basename "${p}")"; do
        [ -f "${c}" ] && [ "$(wc -c < "${c}" | tr -d ' ')" -gt 5000 ] && { echo "found: ${c}"; exit 0; }; done; done
    echo "no screenshot named in the report exists in labs/m14/results/ (or it is under 5 KB)";;
  *) echo "usage: bash labs/m14/accept.sh <runs-routing|alternation-routing|failures-routing|policies-routing|runs-burst|alternation-burst|classes-burst|flow-signal|protected-burst|incident-run|incident-note|note-clean|report-*>" >&2; exit 2;;
esac
