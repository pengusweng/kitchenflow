#!/usr/bin/env bash
# End-to-end order flow against a running API: ordering, kitchen, billing,
# cancellation and platform orders, each with its happy path and error paths.
#
# Needs curl and node, a running API on the test database, and the Robot
# fixtures (users for every role, one menu item at 100 with a 25 modifier):
#
#   npm run test:e2e:prepare            # from server/, once per test database
#   API_BASE_URL=http://localhost:3001 bash scripts/e2e-order-flow.sh
#
# Env: API_BASE_URL (default http://localhost:3000), E2E_FIXTURE_FILE,
# VERBOSE=1 to print every response body.

set -uo pipefail

BASE="${API_BASE_URL:-http://localhost:3000}/api"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURE="${E2E_FIXTURE_FILE:-$SCRIPT_DIR/../../robot/.fixtures/e2e.json}"
RESP="$(mktemp)"
trap 'rm -f "$RESP"' EXIT

PASSED=0
FAILED=0
STATUS=""

if [ -t 1 ]; then GREEN=$'\e[32m' RED=$'\e[31m' BOLD=$'\e[1m' DIM=$'\e[2m' RESET=$'\e[0m'
else GREEN="" RED="" BOLD="" DIM="" RESET=""; fi

# ---------------------------------------------------------------- helpers

section() { printf '\n%s== %s ==%s\n' "$BOLD" "$1" "$RESET"; }

# Reads a dotted path (e.g. kitchen_tickets_order.kitchen_ticket_id or
# order_items_order.0.order_item_id) from the last response body.
field() {
  node -e '
    let value;
    try { value = JSON.parse(require("fs").readFileSync(process.argv[2], "utf8")); } catch { value = undefined; }
    for (const key of process.argv[1].split(".")) {
      if (value === undefined || value === null) break;
      value = value[key];
    }
    if (value === undefined || value === null) process.stdout.write("");
    else if (typeof value === "object") process.stdout.write(JSON.stringify(value));
    else process.stdout.write(String(value));
  ' "$1" "$RESP"
}

# Reads a value from the fixture manifest with a JS expression over `m`.
fixture() {
  node -e '
    const m = JSON.parse(require("fs").readFileSync(process.argv[2], "utf8"));
    process.stdout.write(String(eval(process.argv[1])));
  ' "$1" "$FIXTURE"
}

# call METHOD PATH WHO [JSON_BODY]. WHO is a role key from login (or "" for no
# session); PIN roles always send their PIN, as the apps do.
call() {
  local method=$1 path=$2 who=$3 body=${4-}
  local args=(-s -o "$RESP" -w '%{http_code}' -X "$method" "$BASE$path" -H 'Accept: application/json')
  if [ -n "$who" ]; then
    local token_var="TOKEN_$who" pin_var="PIN_$who"
    args+=(-H "Authorization: Bearer ${!token_var}")
    if [ -n "${!pin_var-}" ]; then args+=(-H "X-Action-Pin: ${!pin_var}"); fi
  fi
  if [ -n "$body" ]; then args+=(-H 'Content-Type: application/json' --data-raw "$body"); fi
  STATUS=$(curl "${args[@]}") || STATUS="000"
  if [ "${VERBOSE:-0}" = "1" ]; then printf '%s   %s %s -> %s %s%s\n' "$DIM" "$method" "$path" "$STATUS" "$(head -c 400 "$RESP")" "$RESET"; fi
}

pass() { PASSED=$((PASSED + 1)); printf '  %sPASS%s %s\n' "$GREEN" "$RESET" "$1"; }
fail() {
  FAILED=$((FAILED + 1))
  printf '  %sFAIL%s %s\n       %s\n' "$RED" "$RESET" "$1" "$2"
  printf '       body: %s\n' "$(head -c 300 "$RESP")"
}

# expect LABEL STATUS [ERROR_CODE]: checks the last response.
expect() {
  local label=$1 want=$2 code=${3-}
  local got_code
  got_code=$(field code)
  if [ "$STATUS" != "$want" ]; then fail "$label" "expected HTTP $want, got $STATUS"
  elif [ -n "$code" ] && [ "$got_code" != "$code" ]; then fail "$label" "expected code $code, got '${got_code}'"
  else pass "$label${code:+ ($code)}"; fi
}

# expect_field LABEL PATH VALUE: compares a field of the last response.
expect_field() {
  local actual
  actual=$(field "$2")
  if [ "$actual" = "$3" ]; then pass "$1"; else fail "$1" "$2: expected '$3', got '$actual'"; fi
}

# expect_money LABEL PATH AMOUNT: compares a decimal field numerically.
expect_money() {
  local actual
  actual=$(field "$2")
  if [ -n "$actual" ] && node -e 'process.exit(Number(process.argv[1]) === Number(process.argv[2]) ? 0 : 1)' "$actual" "$3"; then
    pass "$1"
  else
    fail "$1" "$2: expected $3, got '$actual'"
  fi
}

expect_match() {
  local actual
  actual=$(field "$2")
  if [[ $actual =~ $3 ]]; then pass "$1"; else fail "$1" "$2: '$actual' does not match $3"; fi
}

unique() { printf 'e2e-%s-%s' "$(date +%s)" "$RANDOM"; }

# Creates and confirms an order; sets ORDER_ID, TICKET_ID and ITEM_ID.
confirmed_order() {
  local who=$1 payload=$2
  call POST /orders "$who" "$payload"
  ORDER_ID=$(field order_id)
  ITEM_ID=$(field order_items_order.0.order_item_id)
  call POST "/orders/$ORDER_ID/confirm" "$who"
  TICKET_ID=$(field kitchen_tickets_order.kitchen_ticket_id)
  if [ "$STATUS" != "200" ] || [ -z "$TICKET_ID" ]; then fail "set up a confirmed order" "confirm returned $STATUS"; fi
}

# Takes a queued ticket to READY: staff claims and prepares, head checks and passes.
ticket_to_ready() {
  local ticket=$1
  call POST "/kitchen-fulfillment/$ticket/acknowledge" staff
  call PATCH "/kitchen-ticket/$ticket/preparer" staff "{\"preparer_id\":\"$ID_staff\"}"
  call POST "/kitchen-fulfillment/$ticket/prepare" staff
  call POST "/kitchen-fulfillment/$ticket/for-checking" staff
  call PATCH "/kitchen-ticket/$ticket/checker" head "{\"checker_id\":\"$ID_head\"}"
  call POST "/kitchen-fulfillment/$ticket/check" head
  call POST "/kitchen-fulfillment/qc-attempts/$(field attempt.qc_attempt_id)/pass" head
  if [ "$(field ticket.status)" != "READY" ]; then fail "set up a ready ticket" "ticket did not reach READY ($STATUS)"; fi
}

# ---------------------------------------------------------------- setup

if ! command -v node >/dev/null || ! command -v curl >/dev/null; then
  echo "This script needs curl and node on PATH." >&2; exit 2
fi
if [ ! -f "$FIXTURE" ]; then
  echo "No fixture at $FIXTURE. Run 'npm run test:e2e:prepare' from server/ against the test database first." >&2
  exit 2
fi
if [ "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/auth/me")" != "401" ]; then
  echo "The API at $BASE is not answering. Start it (npm run start) or set API_BASE_URL." >&2; exit 2
fi

PASSWORD=$(fixture 'm.password')
PIN=$(fixture 'm.fixture.pin')
MENU_ID=$(fixture 'm.fixture.item.menu_item_id')
MODIFIER_ID=$(fixture 'm.fixture.modifier.modifier_id')

# login KEY ROLE: signs in the fixture's first user with ROLE as TOKEN_KEY.
login() {
  local key=$1 role=$2 username
  username=$(fixture "m.fixture.users.find((u) => u.role === '$role').username")
  local headers=(-H 'Content-Type: application/json')
  if [ "$role" = "SUPERADMIN" ]; then headers+=(-H "X-Action-Pin: $PIN"); fi
  STATUS=$(curl -s -o "$RESP" -w '%{http_code}' -X POST "$BASE/auth/login" "${headers[@]}" \
    --data-raw "{\"username\":\"$username\",\"password\":\"$PASSWORD\"}")
  expect "$role signs in" 200
  printf -v "TOKEN_$key" '%s' "$(field token)"
  printf -v "ID_$key" '%s' "$(field user.user_id)"
  case $role in SUPERADMIN|SUPERVISOR|KITCHEN_HEAD) printf -v "PIN_$key" '%s' "$PIN" ;; esac
}

printf '%sKitchenFlow order-flow e2e%s against %s\n' "$BOLD" "$RESET" "$BASE"

# ---------------------------------------------------------------- auth

section "Auth"
CASHIER_NAME=$(fixture "m.fixture.users.find((u) => u.role === 'CASHIER_STAFF').username")
ADMIN_NAME=$(fixture "m.fixture.users.find((u) => u.role === 'SUPERADMIN').username")
STATUS=$(curl -s -o "$RESP" -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' \
  --data-raw "{\"username\":\"$CASHIER_NAME\",\"password\":\"wrong-password\"}")
expect "a wrong password is rejected" 401 INVALID_CREDENTIALS
STATUS=$(curl -s -o "$RESP" -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' \
  --data-raw "{\"username\":\"$ADMIN_NAME\",\"password\":\"$PASSWORD\"}")
expect "a superadmin cannot sign in without a PIN" 401 PIN_REQUIRED

login cashier CASHIER_STAFF
login supervisor SUPERVISOR
login admin SUPERADMIN
login head KITCHEN_HEAD
login staff KITCHEN_STAFF

call GET /orders ""
expect "order routes need a session" 401

# ---------------------------------------------------------------- ordering

section "Ordering (cashier, dine-in)"
call POST /orders cashier "{\"order_id\":\"00000000-0000-4000-8000-000000000001\",\"order_channel\":\"TAKEAWAY\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
expect "a client-chosen order_id is rejected" 400
call POST /orders cashier "{\"order_channel\":\"DINE_IN\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
expect "dine-in needs a table" 400 DINE_IN_NO_TABLE_REFERENCE
call POST /orders cashier "{\"order_channel\":\"TAKEAWAY\",\"lines\":[{\"menu_item_id\":\"00000000-0000-4000-8000-0000000000ff\",\"quantity\":1}]}"
expect "an unknown menu item is rejected" 404 MENU_ITEM_NOT_FOUND
call POST /orders cashier "{\"order_channel\":\"TAKEAWAY\",\"lines\":[]}"
expect "an order needs at least one line" 400
call POST /orders staff "{\"order_channel\":\"TAKEAWAY\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
expect "kitchen staff cannot take orders" 403

DINE_IN="{\"order_channel\":\"DINE_IN\",\"table_reference\":\"T-7\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":2,\"modifier_ids\":[\"$MODIFIER_ID\"],\"notes\":\"No onions\"}]}"
call POST /orders cashier "$DINE_IN"
expect "the cashier creates a dine-in draft" 201
expect_field "  it is a draft" status DRAFT
expect_match "  it has an ORD- code" order_code '^ORD-[0-9]{5,}$'
expect_money "  subtotal is 2 x (100 + 25)" subtotal 250
expect_money "  total starts at the subtotal" total 250
ORDER_ID=$(field order_id)
ITEM_ID=$(field order_items_order.0.order_item_id)

call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":500}'
expect "a draft cannot be paid" 409 ORDER_NOT_CONFIRMED
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "a draft cannot be discounted" 409 ORDER_NOT_CONFIRMED

call POST "/orders/$ORDER_ID/confirm" cashier
expect "the cashier confirms the draft" 200
expect_field "  it is confirmed" status CONFIRMED
expect_field "  its ticket is queued" kitchen_tickets_order.status QUEUED
TICKET_ID=$(field kitchen_tickets_order.kitchen_ticket_id)
call POST "/orders/$ORDER_ID/confirm" cashier
expect "a second confirm is rejected" 409 ORDER_NOT_CONFIRMABLE
call GET "/orders/$ORDER_ID" cashier
expect "the order reads back" 200
expect_field "  still confirmed" status CONFIRMED

# ---------------------------------------------------------------- billing

section "Discount and payment"
call POST "/orders/$ORDER_ID/discount" staff '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "kitchen staff cannot apply discounts" 403
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"STUDENT","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "an unknown discount type is rejected" 400
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "the cashier applies a senior citizen discount" 201
# 250 / 1.12 = 223.21 VAT-exclusive; 20% of that is 44.64; 223.21 - 44.64 = 178.57
expect_money "  VAT exemption is 26.79" vat_exempt_amount 26.79
expect_money "  discount is 44.64" discount_amount 44.64
expect_money "  amount due drops to 178.57" total 178.57
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"PWD","id_number":"PWD-9","holder_name":"Juan Cruz"}'
expect "a second discount is rejected" 409 ORDER_ALREADY_DISCOUNTED

call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount":178.57,"amount_tendered":200}'
expect "a client-sent amount is rejected" 400
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":100}'
expect "cash below the total is rejected" 400 INSUFFICIENT_AMOUNT_TENDERED
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CARD","amount_tendered":178.57}'
expect "a card payment needs a reference" 400 PAYMENT_REFERENCE_REQUIRED
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"E_WALLET","amount_tendered":200,"payment_reference":"GCASH-1"}'
expect "an e-wallet payment must match the total" 400 AMOUNT_TENDERED_MISMATCH
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"PLATFORM_SETTLED","amount_tendered":178.57}'
expect "a dine-in order cannot be platform-settled" 400 PAYMENT_METHOD_NOT_ALLOWED
call POST "/orders/$ORDER_ID/payment" staff '{"payment_method":"CASH","amount_tendered":200}'
expect "kitchen staff cannot take payments" 403
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":200}'
expect "the cashier takes 200 cash" 201
expect_money "  the payment is the discounted total" amount 178.57
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":200}'
expect "a second payment is rejected" 409 ORDER_ALREADY_PAID
call GET "/orders/$ORDER_ID" cashier
expect_field "the order is paid" payment_status PAID

# ---------------------------------------------------------------- kitchen

section "Kitchen (preparer, QC, handover)"
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" cashier
expect "a cashier cannot work tickets" 403
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" staff
expect "kitchen staff acknowledge the ticket" 200
expect_field "  it is acknowledged" status ACKNOWLEDGED
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" staff
expect "a second acknowledge is rejected" 409 KITCHEN_TICKET_INVALID_STATUS
call POST "/kitchen-fulfillment/$TICKET_ID/prepare" staff
expect "only the assigned preparer can start" 403 KITCHEN_TICKET_PREPARER_MISMATCH
call PATCH "/kitchen-ticket/$TICKET_ID/preparer" staff "{\"preparer_id\":\"$ID_staff\"}"
expect "kitchen staff claim the ticket" 200
call PATCH "/kitchen-ticket/$TICKET_ID/preparer" head "{\"preparer_id\":\"$ID_head\"}"
expect "the preparer cannot be replaced" 409 KITCHEN_TICKET_PREPARER_ALREADY_ASSIGNED
call POST "/kitchen-fulfillment/$TICKET_ID/prepare" staff
expect "the preparer starts cooking" 200
expect_field "  the ticket is preparing" ticket.status PREPARING
expect_field "  the order is preparing" order.status PREPARING
call POST "/kitchen-fulfillment/$TICKET_ID/hand-over" staff
expect "a ticket cannot be handed over before QC" 409 KITCHEN_TICKET_INVALID_STATUS
call POST "/kitchen-fulfillment/$TICKET_ID/for-checking" staff
expect "the preparer sends it for checking" 200
expect_field "  it waits for QC" status FOR_CHECKING

call PATCH "/kitchen-ticket/$TICKET_ID/checker" staff "{\"checker_id\":\"$ID_staff\"}"
expect "kitchen staff cannot assign a checker" 403
call POST "/kitchen-fulfillment/$TICKET_ID/check" head
expect "only the assigned checker can check" 403 INVALID_CHECKER_FOR_TICKET
call PATCH "/kitchen-ticket/$TICKET_ID/checker" head "{\"checker_id\":\"$ID_head\"}"
expect "the kitchen head assigns themself as checker" 200
call POST "/kitchen-fulfillment/$TICKET_ID/check" staff
expect "kitchen staff cannot run QC" 403
call POST "/kitchen-fulfillment/$TICKET_ID/check" head
expect "the checker starts QC" 200
expect_field "  the ticket is checking" ticket.status CHECKING
ATTEMPT_ID=$(field attempt.qc_attempt_id)

call POST "/kitchen-fulfillment/qc-attempts/$ATTEMPT_ID/reject" head '{"rejections":[]}'
expect "a rejection needs at least one portion" 400
call POST "/kitchen-fulfillment/qc-attempts/$ATTEMPT_ID/reject" head \
  "{\"rejections\":[{\"order_item_id\":\"$ITEM_ID\",\"portion_number\":1,\"rejection_reason\":\"INCOMPLETE\",\"description\":\"Missing the extra rice\"}]}"
expect "the checker rejects one portion" 200
expect_field "  the ticket goes back for rework" ticket.status REWORKING
expect_field "  the attempt failed" attempt.status FAILED
call POST "/kitchen-fulfillment/qc-attempts/$ATTEMPT_ID/pass" head
expect "a failed attempt cannot be passed" 409

call POST "/kitchen-fulfillment/$TICKET_ID/for-checking" staff
expect "the reworked ticket goes back for checking" 200
call POST "/kitchen-fulfillment/$TICKET_ID/check" head
expect "the checker starts a second QC" 200
expect_field "  this is attempt 2" attempt.attempt_number 2
ATTEMPT_ID=$(field attempt.qc_attempt_id)
call POST "/kitchen-fulfillment/qc-attempts/$ATTEMPT_ID/pass" head
expect "the checker passes it" 200
expect_field "  the ticket is ready" ticket.status READY

call POST "/kitchen-fulfillment/$TICKET_ID/hand-over" staff
expect "the ticket is handed over" 200
expect_field "  the order is completed" order.status COMPLETED
expect_field "  the ticket is handed over" handedOverTicket.status HANDED_OVER
call POST "/kitchen-fulfillment/$TICKET_ID/hand-over" staff
expect "a second handover is rejected" 409
call POST "/orders/$ORDER_ID/cancel" supervisor '{"cancellation_reason":"Too late"}'
# The handed-over ticket is checked before the order, so this names the ticket.
expect "a completed order cannot be cancelled" 409 KITCHEN_TICKET_INVALID_STATUS

# ---------------------------------------------------------------- cancel

section "Cancellation"
TAKEAWAY="{\"order_channel\":\"TAKEAWAY\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
call POST /orders cashier "$TAKEAWAY"
DRAFT_ID=$(field order_id)
call POST "/orders/$DRAFT_ID/cancel" cashier '{}'
expect "a cashier cannot cancel" 403
call POST "/orders/$DRAFT_ID/cancel" supervisor '{}'
expect "a supervisor cancels a draft without a reason" 200
expect_field "  it is cancelled" status CANCELLED
call POST "/orders/$DRAFT_ID/cancel" supervisor '{}'
expect "a second cancel is rejected" 409 ORDER_NOT_DRAFT
call POST "/orders/$DRAFT_ID/confirm" cashier
expect "a cancelled order cannot be confirmed" 409 ORDER_NOT_CONFIRMABLE

confirmed_order cashier "$TAKEAWAY"
call POST "/orders/$ORDER_ID/cancel" supervisor '{}'
expect "an order with a ticket needs a reason" 400 CANCELLATION_REASON_REQUIRED
call POST "/orders/$ORDER_ID/cancel" admin '{"cancellation_reason":"Customer left"}'
expect "the superadmin cancels it with a reason" 200
expect_field "  the order is cancelled" status CANCELLED
expect_field "  its ticket is cancelled too" kitchen_tickets_order.status CANCELLED
expect_field "  the reason is kept" cancellation_reason "Customer left"
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" staff
expect "the kitchen cannot pick up a cancelled ticket" 409 KITCHEN_TICKET_INVALID_STATUS
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":200}'
expect "a cancelled order cannot be paid" 409 ORDER_CANCELLED
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"PWD","id_number":"PWD-9","holder_name":"Juan Cruz"}'
expect "a cancelled order cannot be discounted" 409 ORDER_CANCELLED

# ---------------------------------------------------------------- platform

section "GrabFood (platform-settled)"
call POST /menu-channels admin "{\"menu_item_id\":\"$MENU_ID\",\"order_channel\":\"GRABFOOD\",\"price\":150}"
if [ "$STATUS" = "201" ] || [ "$STATUS" = "409" ]; then pass "the item has a GrabFood price"
else fail "the item has a GrabFood price" "expected 201 or 409, got $STATUS"; fi

call POST /orders cashier "{\"order_channel\":\"GRABFOOD\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
expect "a GrabFood order needs its references" 400 EMPTY_DELIVERY_REFERENCES
REFERENCE=$(unique)
GRAB="{\"order_channel\":\"GRABFOOD\",\"merchant_store_reference\":\"store-1\",\"external_order_reference\":\"$REFERENCE\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
call POST /orders cashier "$GRAB"
expect "the cashier creates a GrabFood draft" 201
GRAB_ID=$(field order_id)
call POST /orders cashier "{\"order_channel\":\"GRABFOOD\",\"merchant_store_reference\":\" store-1 \",\"external_order_reference\":\" $REFERENCE \",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":1}]}"
expect "the same platform order cannot be entered twice" 409 DUPLICATE_RESOURCE

call POST "/orders/$GRAB_ID/confirm" cashier
expect "confirming it" 200
expect_field "  pays it automatically" payment_status PAID
TICKET_ID=$(field kitchen_tickets_order.kitchen_ticket_id)
call POST "/orders/$GRAB_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":200}'
expect "a platform order cannot be paid again" 409 ORDER_ALREADY_PAID
call POST "/orders/$GRAB_ID/discount" cashier '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-1","holder_name":"Lola Nena"}'
expect "a platform order cannot be discounted" 400 DISCOUNT_NOT_ALLOWED_FOR_PLATFORM

ticket_to_ready "$TICKET_ID"
call POST "/kitchen-fulfillment/$TICKET_ID/hand-over" staff
expect "a delivery handover needs photos" 400 EMPTY_HANDOFF_IMAGES
call GET "/orders/$GRAB_ID" cashier
expect_field "  the order is still preparing" status PREPARING

# ---------------------------------------------------------------- summary

printf '\n%s%d passed%s, ' "$GREEN" "$PASSED" "$RESET"
if [ "$FAILED" -gt 0 ]; then printf '%s%d failed%s\n' "$RED" "$FAILED" "$RESET"; exit 1; fi
printf '0 failed\n'
