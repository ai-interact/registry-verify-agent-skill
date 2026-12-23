#!/bin/sh
# Make one paid Registry Verify lookup with AgentCash.
#
# This spends USDC on Base from your AgentCash wallet. Check the live quote
# and your wallet spending limit before running. Set up your wallet with
# `npx agentcash@0.17.1 onboard` and fund it with `npx agentcash@0.17.1 fund`.
#
# Set MAX_USD to the approved spending limit per request in US dollars.
# Omit the state to search all four supported states for the same quote.
set -eu

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
  echo 'Usage: MAX_USD=<limit> sh examples/agentcash.sh "<business name>" [FL|NY|CA|CO]' >&2
  exit 2
fi

CHARGE_URL="https://myproceeds.xyz/api/pay/cmupojkok000bjz043ecdfmec/verify-us-business"
NAME=$(python3 - "$1" "${MAX_USD:-}" <<'PYTHON'
import re, sys, urllib.parse
from decimal import Decimal
name, limit = sys.argv[1:]
if not name.strip():
    raise SystemExit("Supply a business name")
if not re.fullmatch(r"(?:0|[1-9][0-9]{0,5})(?:\.[0-9]{1,6})?", limit) or Decimal(limit) <= 0:
    raise SystemExit("Set MAX_USD to a positive decimal spending limit")
print(urllib.parse.quote(name, safe=""))
PYTHON
)
QUERY="name=$NAME"
if [ "$#" -eq 2 ]; then
  STATE=$(printf "%s" "$2" | tr "[:lower:]" "[:upper:]")
  case "$STATE" in
    FL|NY|CA|CO) QUERY="state=$STATE&$QUERY" ;;
    *) echo 'Expected FL, NY, CA or CO' >&2; exit 2 ;;
  esac
fi
npx agentcash@0.17.1 fetch "$CHARGE_URL?$QUERY" --max-amount "$MAX_USD"
