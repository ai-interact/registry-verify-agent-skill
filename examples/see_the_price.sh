#!/bin/sh
# Show what one Registry Verify lookup costs, without paying.
#
# The first request to the charge URL answers 402 Payment Required. Its
# PAYMENT-REQUIRED header is base64 encoded JSON that lists the accepted
# x402 offers. This script decodes it and prints the USDC offers on Base. Nothing is paid.
#
# Usage: sh examples/see_the_price.sh
set -eu

CHARGE_URL="https://myproceeds.xyz/api/pay/cmupojkok000bjz043ecdfmec/verify-us-business"

python3 - "$CHARGE_URL?state=FL&name=Publix%20Super%20Markets" <<'PYTHON'
import base64, binascii, json, re, subprocess, sys
from decimal import Decimal
from email.parser import BytesHeaderParser

response = subprocess.run(
    ["curl", "-q", "-sS", "--max-time", "20", "-D", "-", "-o", "/dev/null", sys.argv[1]],
    stdout=subprocess.PIPE,
)
if response.returncode:
    raise SystemExit("Unable to read the quote")
# Curl may include a proxy handshake or informational response before the final headers.
headers = response.stdout.replace(b"\r\n", b"\n").rstrip(b"\n").split(b"\n\n")[-1]
status, _, fields = headers.partition(b"\n")
if status.split()[1:2] != [b"402"] or not status.startswith(b"HTTP/"):
    raise SystemExit("Expected HTTP 402 Payment Required")
values = BytesHeaderParser().parsebytes(fields).get_all("payment-required", [])
if len(values) != 1:
    raise SystemExit("Expected one PAYMENT-REQUIRED header")
try:
    token = str(values[0]).strip()
    challenge = json.loads(base64.b64decode(token + "=" * (-len(token) % 4), validate=True))
except (ValueError, binascii.Error):
    raise SystemExit("Invalid payment quote")
if not isinstance(challenge, dict) or challenge.get("x402Version") != 2:
    raise SystemExit("Expected an x402 version 2 challenge")
offers = challenge.get("accepts")
if not isinstance(offers, list):
    raise SystemExit("Missing payment quote")
shown = False
for option in offers:
    if not isinstance(option, dict) or option.get("network") != "eip155:8453":
        continue
    if str(option.get("asset")).lower() != "0x833589fcd6edb6e08f4c7c32d4f71b54bda02913":
        continue
    if option.get("scheme") != "exact":
        continue
    units = str(option.get("amount"))
    if not units.isascii() or not units.isdigit() or len(units) > 24 or int(units) == 0:
        raise SystemExit("Unexpected payment amount")
    if not re.fullmatch(r"0x[0-9a-fA-F]{40}", str(option.get("payTo"))):
        raise SystemExit("Invalid payment recipient")
    print("network:", option["network"])
    print("asset:  ", option["asset"])
    print("amount: ", units, "base units =", Decimal(units).scaleb(-6), "USDC")
    print("pay to: ", option["payTo"])
    print()
    shown = True
if not shown:
    raise SystemExit("No USDC quote on Base")
PYTHON
