#!/usr/bin/env bash
# Copy to env.sh, fill in YOUR values, then:  source env.sh
# There are deliberately NO default values for project, region or zone.
# Pick a zone where your project has L4 GPU quota (see check-quota.sh).
export PROJECT_ID=""            # a dedicated, disposable project is safest
export REGION=""                # example form: <continent>-<area><n>
export ZONE=""                  # example form: <region>-<letter>, must be inside REGION
export CLUSTER_NAME="opsmate-gpu"
export BILLING_ACCOUNT_ID=""    # only needed to list budgets
# export I_UNDERSTAND_THIS_BILLS=yes   # uncomment only when you are ready to create billable resources
export KUBECONFIG="$HOME/.kube/opsmate-gpu.yaml"
