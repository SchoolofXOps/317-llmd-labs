#!/usr/bin/env bash
# How much of the traffic did the pods that joined during a burst take?
#   bash labs/m9/share.sh scale-1 scale-2 scale-3
# From results/<label>.load.log: "new" pods are those first seen in an answer more than 20 s after the load started. Fair share
# is the number of new pods divided by the number of pods in all. Per run it prints when the first new pod answered, how many
# pods were new, their share of the answers in the 30 s after that, their share between second 65 and 88 of the run, the fair
# share, and the totals of the whole run.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-9s %-14s %-9s %-15s %-15s %-10s %s\n' run first_new_pod new_pods share_first_30s share_65_to_88s fair_share run_summary
for L in "$@"; do
  F="${HERE}/results/${L}.load.log"; [ -f "${F}" ] || continue
  awk -v L="${L}" -v sum="$(tail -n 1 "${F}" | sed 's/load-summary //')" '
    /^load-start/ {t0 = $2; next}
    /^load-summary/ {next}
    $2 == 200 {t = $1 - t0; if (!($4 in first)) {first[$4] = t; order[++n] = $4}; ans[++m] = t " " $4}
    END {
      tn = 1e9; nn = 0
      for (i = 1; i <= n; i++) if (first[order[i]] > 20) {nn++; isnew[order[i]] = 1; if (first[order[i]] < tn) tn = first[order[i]]}
      for (i = 1; i <= m; i++) {split(ans[i], a, " ")
        if (a[1] >= tn && a[1] < tn + 30) {tot++; if (a[2] in isnew) nw++}
        if (a[1] >= 65 && a[1] < 88) {tot2++; if (a[2] in isnew) nw2++}}
      printf "%-9s +%-13.0f %-9d %-15s %-15s %-10s %s\n", L, tn, nn, (tot ? sprintf("%.0f%% (%d/%d)", 100 * nw / tot, nw, tot) : "-"), (tot2 ? sprintf("%.0f%% (%d/%d)", 100 * nw2 / tot2, nw2, tot2) : "-"), sprintf("%.0f%%", 100 * nn / n), sum
    }' "${F}"
done
