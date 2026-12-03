#!/usr/bin/env bash
# End-to-end order flow against a running API: ordering, discount, payment,
# kitchen QC and handover, cancellation, refund, void and GrabFood orders, each
# with its happy path and error paths. Needs curl and node.
#
# Against your dev server and database (the default): signs in as the users
# from prisma/seed-test.ts and picks an active, available menu item through
# the API. It creates real orders, notes them as made by this script, and
# never changes the menu.
#
#   bash scripts/e2e-order-flow.sh
#
# Against the test database with the Robot fixtures instead:
#
#   npm run test:e2e:prepare
#   bash scripts/e2e-order-flow.sh --fixtures
#
# Env: API_BASE_URL (default http://localhost:3000), E2E_FIXTURE_FILE,
# VERBOSE=1 to print every response body. Run from anywhere.

set -uo pipefail

BASE="${API_BASE_URL:-http://localhost:3000}/api"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
FIXTURE="${E2E_FIXTURE_FILE:-$SERVER_DIR/../robot/.fixtures/e2e.json}"
NOTE="Created by scripts/e2e-order-flow.sh"
RESP="$(mktemp)"
CONFIG="$(mktemp)"
trap 'rm -f "$RESP" "$CONFIG"' EXIT

USE_FIXTURES=0
if [ "${1-}" = "--fixtures" ]; then USE_FIXTURES=1; fi

PASSED=0
FAILED=0
SKIPPED=0
STATUS=""

if [ -t 1 ]; then GREEN=$'\e[32m' RED=$'\e[31m' YELLOW=$'\e[33m' BOLD=$'\e[1m' DIM=$'\e[2m' RESET=$'\e[0m'
else GREEN="" RED="" YELLOW="" BOLD="" DIM="" RESET=""; fi

# ---------------------------------------------------------------- helpers

section() { printf '\n%s== %s ==%s\n' "$BOLD" "$1" "$RESET"; }

# Reads a dotted path (e.g. kitchen_tickets_order.kitchen_ticket_id or
# order_items_order.0.order_item_id) from a JSON file, the last response by default.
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
  ' "$1" "${2:-$RESP}"
}

# call METHOD PATH WHO [JSON_BODY]. WHO is a key passed to login (or "" for no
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
skip() { SKIPPED=$((SKIPPED + 1)); printf '  %sSKIP%s %s\n' "$YELLOW" "$RESET" "$1"; }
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

# The subtotal the last order response's lines add up to, to the centavo.
lines_subtotal() {
  node -e '
    const order = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
    let cents = 0;
    for (const line of order.order_items_order) {
      let unit = Math.round(Number(line.unit_price) * 100);
      for (const modifier of line.order_item_modifiers_order_item) unit += Math.round(Number(modifier.additional_price) * 100);
      cents += unit * line.quantity;
    }
    process.stdout.write((cents / 100).toFixed(2));
  ' "$RESP"
}

# senior SUBTOTAL: prints "vat_exempt discount total" for a senior/PWD discount:
# VAT comes off first (subtotal / 1.12), then 20% of what is left.
senior() {
  node -e '
    const subtotal = Math.round(Number(process.argv[1]) * 100);
    const vatExclusive = Math.round(subtotal / 1.12);
    const discount = Math.round(vatExclusive * 0.2);
    const parts = [subtotal - vatExclusive, discount, vatExclusive - discount];
    process.stdout.write(parts.map((cents) => (cents / 100).toFixed(2)).join(" "));
  ' "$1"
}

# money EXPRESSION: evaluates a JS expression and prints it to two decimals.
money() { node -e 'process.stdout.write(Number(eval(process.argv[1])).toFixed(2))' "$1"; }

unique() { printf 'e2e-%s-%s' "$(date +%s)" "$RANDOM"; }

# order_body CHANNEL ITEM QUANTITY [EXTRA_JSON_FIELDS]: an order with one line.
order_body() {
  printf '{"order_channel":"%s","notes":"%s",%s"lines":[{"menu_item_id":"%s","quantity":%s}]}' \
    "$1" "$NOTE" "${4:+$4,}" "$2" "$3"
}

# Creates and confirms an order; sets ORDER_ID and TICKET_ID.
confirmed_order() {
  local who=$1 payload=$2
  call POST /orders "$who" "$payload"
  ORDER_ID=$(field order_id)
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
if [ "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/auth/me")" != "401" ]; then
  echo "The API at $BASE is not answering. Start it (npm run start:dev) or set API_BASE_URL." >&2; exit 2
fi

# CONFIG holds { pin, users: { ROLE: { username, password } } } for every role used.
if [ "$USE_FIXTURES" = "1" ]; then
  if [ ! -f "$FIXTURE" ]; then
    echo "No fixture at $FIXTURE. Run 'npm run test:e2e:prepare' from server/ against the test database first." >&2
    exit 2
  fi
  node -e '
    const m = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
    const users = {};
    for (const user of m.fixture.users) {
      if (!users[user.role]) users[user.role] = { username: user.username, password: m.password };
    }
    process.stdout.write(JSON.stringify({ pin: m.fixture.pin, users }));
  ' "$FIXTURE" > "$CONFIG"
else
  # The seed hashes DEMO_SEED_PASSWORD / DEMO_SEED_PIN when .env sets them,
  # otherwise each user's own seed password and the seed PIN; mirror that.
  # node with ts-node's hook, not npx: Windows' npx.cmd drops multi-line -e scripts.
  if ! (cd "$SERVER_DIR" && TS_NODE_PROJECT=prisma/tsconfig.seed.json node -r ts-node/register/transpile-only -e '
    const seed = require("./prisma/seed-test");
    const users = {};
    for (const user of seed.TEST_USERS) {
      if (!users[user.role]) {
        users[user.role] = { username: user.username, password: process.env.DEMO_SEED_PASSWORD || user.password };
      }
    }
    console.log(JSON.stringify({ pin: process.env.DEMO_SEED_PIN || seed.TEST_PIN, users }));
  ' > "$CONFIG"); then
    echo "Could not read the seeded users from prisma/seed-test.ts." >&2; exit 2
  fi
fi
PIN=$(field pin "$CONFIG")

# login KEY ROLE: signs in that role's user as TOKEN_KEY / ID_KEY.
login() {
  local key=$1 role=$2
  local username password
  username=$(field "users.$role.username" "$CONFIG")
  password=$(field "users.$role.password" "$CONFIG")
  local body
  body=$(node -e 'process.stdout.write(JSON.stringify({ username: process.argv[1], password: process.argv[2] }))' "$username" "$password")
  local headers=(-H 'Content-Type: application/json')
  if [ "$role" = "SUPERADMIN" ]; then headers+=(-H "X-Action-Pin: $PIN"); fi
  STATUS=$(curl -s -o "$RESP" -w '%{http_code}' -X POST "$BASE/auth/login" "${headers[@]}" --data-raw "$body")
  expect "$role ($username) signs in" 200
  printf -v "TOKEN_$key" '%s' "$(field token)"
  printf -v "ID_$key" '%s' "$(field user.user_id)"
  case $role in SUPERADMIN|SUPERVISOR|KITCHEN_HEAD) printf -v "PIN_$key" '%s' "$PIN" ;; esac
}

printf '%sKitchenFlow order-flow e2e%s against %s\n' "$BOLD" "$RESET" "$BASE"
if [ "$USE_FIXTURES" = "1" ]; then echo "Users and menu item: Robot fixtures"
else echo "Users: seeded test_* accounts. Orders created here are real and noted \"$NOTE\"."; fi

# ---------------------------------------------------------------- auth

section "Auth"
CASHIER_NAME=$(field users.CASHIER_STAFF.username "$CONFIG")
ADMIN_NAME=$(field users.SUPERADMIN.username "$CONFIG")
ADMIN_PASSWORD=$(field users.SUPERADMIN.password "$CONFIG")
STATUS=$(curl -s -o "$RESP" -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' \
  --data-raw "{\"username\":\"$CASHIER_NAME\",\"password\":\"wrong-password\"}")
expect "a wrong password is rejected" 401 INVALID_CREDENTIALS
STATUS=$(curl -s -o "$RESP" -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' \
  --data-raw "$(node -e 'process.stdout.write(JSON.stringify({ username: process.argv[1], password: process.argv[2] }))' "$ADMIN_NAME" "$ADMIN_PASSWORD")")
expect "a superadmin cannot sign in without a PIN" 401 PIN_REQUIRED

login cashier CASHIER_STAFF
login supervisor SUPERVISOR
login admin SUPERADMIN
login head KITCHEN_HEAD
login staff KITCHEN_STAFF

call GET /orders ""
expect "order routes need a session" 401

# ---------------------------------------------------------------- menu

section "Menu item"
if [ "$USE_FIXTURES" = "1" ]; then
  MENU_ID=$(field fixture.item.menu_item_id "$FIXTURE")
  MODIFIER_ID=$(field fixture.modifier.modifier_id "$FIXTURE")
  call POST /menu-channels admin "{\"menu_item_id\":\"$MENU_ID\",\"order_channel\":\"GRABFOOD\",\"price\":150}"
  if [ "$STATUS" = "201" ] || [ "$STATUS" = "409" ]; then pass "the fixture item has a GrabFood price"
  else fail "the fixture item has a GrabFood price" "expected 201 or 409, got $STATUS"; fi
  GRAB_ID=$MENU_ID
else
  call GET "/brands?activeOnly=true&limit=100" admin
  BRANDS="$(mktemp)"
  cp "$RESP" "$BRANDS"
  call GET "/menu-catalog?status=active&availability=available&limit=100" admin
  expect "the menu catalog loads" 200
  # Orderable: active, available, an active recipe and an active brand. The
  # main item prefers one with an active add-on; GrabFood needs an available
  # GrabFood price.
  PICKED=$(node -e '
    const fs = require("fs");
    const brands = new Set(JSON.parse(fs.readFileSync(process.argv[1], "utf8")).data.map((brand) => brand.brand_id));
    const items = JSON.parse(fs.readFileSync(process.argv[2], "utf8")).data.filter((item) =>
      item.is_active && item.is_available && item.recipe && item.recipe.is_active && brands.has(item.brand_id));
    const activeAddOn = (item) => (item.menuItemModifiers || []).find((link) => link.modifier && link.modifier.is_active);
    const main = items.find(activeAddOn) || items[0];
    const onGrab = (channel) => channel.order_channel === "GRABFOOD" && channel.is_available;
    const grab = items.find((item) => (item.menuChannels || []).some(onGrab));
    const addOn = main && activeAddOn(main);
    process.stdout.write([main ? main.menu_item_id : "", addOn ? addOn.modifier_id : "", grab ? grab.menu_item_id : "",
      main ? main.name : ""].join("\t"));
  ' "$BRANDS" "$RESP")
  rm -f "$BRANDS"
  IFS=$'\t' read -r MENU_ID MODIFIER_ID GRAB_ID MENU_NAME <<< "$PICKED"
  if [ -z "$MENU_ID" ]; then
    echo "No orderable menu item found (active, available, active recipe and brand)." >&2; exit 1
  fi
  pass "using \"$MENU_NAME\"${MODIFIER_ID:+ with an add-on}"
fi

# ---------------------------------------------------------------- ordering

section "Ordering (cashier, dine-in)"
call POST /orders cashier "$(order_body TAKEAWAY "$MENU_ID" 1 '"order_id":"00000000-0000-4000-8000-000000000001"')"
expect "a client-chosen order_id is rejected" 400
call POST /orders cashier "$(order_body DINE_IN "$MENU_ID" 1)"
expect "dine-in needs a table" 400 DINE_IN_NO_TABLE_REFERENCE
call POST /orders cashier "$(order_body TAKEAWAY 00000000-0000-4000-8000-0000000000ff 1)"
expect "an unknown menu item is rejected" 404 MENU_ITEM_NOT_FOUND
call POST /orders cashier "{\"order_channel\":\"TAKEAWAY\",\"lines\":[]}"
expect "an order needs at least one line" 400
call POST /orders staff "$(order_body TAKEAWAY "$MENU_ID" 1)"
expect "kitchen staff cannot take orders" 403

ADD_ON=""
if [ -n "$MODIFIER_ID" ]; then ADD_ON=",\"modifier_ids\":[\"$MODIFIER_ID\"]"; fi
DINE_IN="{\"order_channel\":\"DINE_IN\",\"table_reference\":\"T-7\",\"notes\":\"$NOTE\",\"lines\":[{\"menu_item_id\":\"$MENU_ID\",\"quantity\":2$ADD_ON,\"notes\":\"No onions\"}]}"
call POST /orders cashier "$DINE_IN"
expect "the cashier creates a dine-in draft for 2" 201
expect_field "  it is a draft" status DRAFT
expect_match "  it has an ORD- code" order_code '^ORD-[0-9]{5,}$'
SUBTOTAL=$(lines_subtotal)
expect_money "  subtotal is the lines' total ($SUBTOTAL)" subtotal "$SUBTOTAL"
expect_money "  total starts at the subtotal" total "$SUBTOTAL"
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
read -r VAT_EXEMPT DISCOUNT TOTAL <<< "$(senior "$SUBTOTAL")"
call POST "/orders/$ORDER_ID/discount" staff '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "kitchen staff cannot apply discounts" 403
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"STUDENT","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "an unknown discount type is rejected" 400
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-123","holder_name":"Lola Nena"}'
expect "the cashier applies a senior citizen discount" 201
expect_money "  VAT exemption is $VAT_EXEMPT" vat_exempt_amount "$VAT_EXEMPT"
expect_money "  discount is $DISCOUNT" discount_amount "$DISCOUNT"
expect_money "  amount due drops to $TOTAL" total "$TOTAL"
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"PWD","id_number":"PWD-9","holder_name":"Juan Cruz"}'
expect "a second discount is rejected" 409 ORDER_ALREADY_DISCOUNTED

CASH=$(money "Math.ceil($TOTAL) + 100")
OVER=$(money "$TOTAL + 1")
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CASH\",\"amount\":$TOTAL,\"amount_tendered\":$CASH}"
expect "a client-sent amount is rejected" 400
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":0.01}'
expect "cash below the total is rejected" 400 INSUFFICIENT_AMOUNT_TENDERED
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CARD\",\"amount_tendered\":$TOTAL}"
expect "a card payment needs a reference" 400 PAYMENT_REFERENCE_REQUIRED
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"E_WALLET\",\"amount_tendered\":$OVER,\"payment_reference\":\"GCASH-1\"}"
expect "an e-wallet payment must match the total" 400 AMOUNT_TENDERED_MISMATCH
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"PLATFORM_SETTLED\",\"amount_tendered\":$TOTAL}"
expect "a dine-in order cannot be platform-settled" 400 PAYMENT_METHOD_NOT_ALLOWED
call POST "/orders/$ORDER_ID/payment" staff "{\"payment_method\":\"CASH\",\"amount_tendered\":$CASH}"
expect "kitchen staff cannot take payments" 403
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CASH\",\"amount_tendered\":$CASH}"
expect "the cashier takes $CASH cash" 201
expect_money "  the payment is the discounted total" amount "$TOTAL"
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CASH\",\"amount_tendered\":$CASH}"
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
  "{\"rejections\":[{\"order_item_id\":\"$ITEM_ID\",\"portion_number\":1,\"rejection_reason\":\"INCOMPLETE\",\"description\":\"Missing a component\"}]}"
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
expect "a completed order cannot be cancelled" 409 ORDER_ALREADY_COMPLETED

# ---------------------------------------------------------------- cancel

section "Cancellation"
TAKEAWAY=$(order_body TAKEAWAY "$MENU_ID" 1)
call POST /orders cashier "$TAKEAWAY"
DRAFT_ID=$(field order_id)
call POST "/orders/$DRAFT_ID/cancel" cashier '{}'
expect "a cashier cannot cancel" 403
call POST "/orders/$DRAFT_ID/cancel" supervisor '{}'
expect "a supervisor cancels a draft without a reason" 200
expect_field "  it is cancelled" status CANCELLED
call POST "/orders/$DRAFT_ID/cancel" supervisor '{}'
expect "a second cancel is rejected" 409 ORDER_ALREADY_CANCELLED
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
call POST "/orders/$ORDER_ID/payment" cashier '{"payment_method":"CASH","amount_tendered":1000}'
expect "a cancelled order cannot be paid" 409 ORDER_CANCELLED
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"PWD","id_number":"PWD-9","holder_name":"Juan Cruz"}'
expect "a cancelled order cannot be discounted" 409 ORDER_CANCELLED

# ---------------------------------------------------------------- refund

section "Refund"
call POST "/orders/00000000-0000-4000-8000-0000000000ff/refund" supervisor '{"refund_reason":"Wrong order served"}'
expect "an unknown order cannot be refunded" 404 ORDER_NOT_FOUND

confirmed_order cashier "$TAKEAWAY"
REFUND_TOTAL=$(field total)
REFUND_CASH=$(money "Math.ceil($REFUND_TOTAL) + 100")

call POST "/orders/$ORDER_ID/refund" cashier '{"refund_reason":"Wrong order served"}'
expect "a cashier cannot refund" 403
call POST "/orders/$ORDER_ID/refund" supervisor '{"refund_reason":"   "}'
expect "a blank refund reason is rejected" 400
call POST "/orders/$ORDER_ID/refund" supervisor '{"refund_reason":"Wrong order served"}'
expect "an unpaid order cannot be refunded" 404 PAYMENT_NOT_FOUND

call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CASH\",\"amount_tendered\":$REFUND_CASH}"
expect "the cashier pays the order before refund" 201
call POST "/orders/$ORDER_ID/refund" supervisor '{"refund_reason":"Wrong order served"}'
expect "the supervisor refunds the paid order" 200
expect_field "  the refund reason is kept" refund_reason "Wrong order served"
expect_field "  the refunder is recorded" refunded_by_id "$ID_supervisor"
expect_match "  refunded_at is set" refunded_at '^20[0-9]{2}-'
call GET "/orders/$ORDER_ID" cashier
expect_field "  the order payment status is refunded" payment_status REFUNDED

call POST "/orders/$ORDER_ID/refund" supervisor '{"refund_reason":"Duplicate refund"}'
expect "a second refund is rejected" 409 ORDER_ALREADY_REFUNDED
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CASH\",\"amount_tendered\":$REFUND_CASH}"
expect "a refunded order cannot be paid again" 409 ORDER_ALREADY_REFUNDED
call POST "/orders/$ORDER_ID/discount" cashier '{"discount_type":"PWD","id_number":"PWD-9","holder_name":"Juan Cruz"}'
expect "a refunded order cannot be discounted" 409 ORDER_ALREADY_REFUNDED

# Clear the queued ticket off the kitchen board.
call POST "/orders/$ORDER_ID/cancel" supervisor '{"cancellation_reason":"E2E script cleanup"}'
expect "the supervisor cancels the leftover refunded order" 200

# ---------------------------------------------------------------- void

section "Void"
call POST "/orders/00000000-0000-4000-8000-0000000000ff/void" cashier
expect "an unknown order cannot be voided" 404 ORDER_NOT_FOUND

call POST /orders cashier "$TAKEAWAY"
VOID_DRAFT=$(field order_id)
call POST "/orders/$VOID_DRAFT/void" staff
expect "kitchen staff cannot void" 403
call POST "/orders/$VOID_DRAFT/void" cashier
expect "a cashier voids a draft" 200
expect_field "  it is voided" status VOIDED
expect_field "  the voider is recorded" voided_by_id "$ID_cashier"
expect_match "  voided_at is set" voided_at '^20[0-9]{2}-'
call POST "/orders/$VOID_DRAFT/void" supervisor
expect "a second void is rejected" 409 ORDER_ALREADY_VOIDED
call POST "/orders/$VOID_DRAFT/confirm" cashier
expect "a voided order cannot be confirmed" 409 ORDER_NOT_CONFIRMABLE
call POST "/orders/$VOID_DRAFT/cancel" supervisor '{}'
expect "a voided order cannot be cancelled" 409 ORDER_ALREADY_VOIDED
call POST "/orders/$VOID_DRAFT/payment" cashier '{"payment_method":"CASH","amount_tendered":1000}'
expect "a voided order cannot be paid" 409 ORDER_VOIDED
call POST "/orders/$VOID_DRAFT/discount" cashier '{"discount_type":"PWD","id_number":"PWD-9","holder_name":"Juan Cruz"}'
expect "a voided order cannot be discounted" 409 ORDER_VOIDED

confirmed_order cashier "$TAKEAWAY"
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" staff
expect "kitchen staff acknowledge the ticket before void" 200
call POST "/orders/$ORDER_ID/void" supervisor
expect "a supervisor voids a confirmed order with an acknowledged ticket" 200
expect_field "  the order is voided" status VOIDED
expect_field "  its ticket is voided too" kitchen_tickets_order.status VOIDED
expect_match "  ticket voided_at is set" kitchen_tickets_order.voided_at '^20[0-9]{2}-'
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" staff
expect "the kitchen cannot pick up a voided ticket" 409 KITCHEN_TICKET_INVALID_STATUS

confirmed_order cashier "$TAKEAWAY"
VOID_PAID_TOTAL=$(field total)
VOID_PAID_CASH=$(money "Math.ceil($VOID_PAID_TOTAL) + 100")
call POST "/orders/$ORDER_ID/payment" cashier "{\"payment_method\":\"CASH\",\"amount_tendered\":$VOID_PAID_CASH}"
expect "the cashier pays an order to test void rejection" 201
call POST "/orders/$ORDER_ID/void" admin
expect "a paid order cannot be voided" 409 ORDER_ALREADY_PAID
call POST "/kitchen-fulfillment/$TICKET_ID/acknowledge" staff
call PATCH "/kitchen-ticket/$TICKET_ID/preparer" staff "{\"preparer_id\":\"$ID_staff\"}"
call POST "/kitchen-fulfillment/$TICKET_ID/prepare" staff
call POST "/orders/$ORDER_ID/void" admin
expect "a preparing order cannot be voided" 409 ORDER_INVALID_STATUS
call POST "/orders/$ORDER_ID/cancel" supervisor '{"cancellation_reason":"E2E script cleanup"}'
expect "the supervisor cancels the leftover preparing order" 200

# ---------------------------------------------------------------- platform

section "GrabFood (platform-settled)"
if [ -z "$GRAB_ID" ]; then
  skip "no orderable menu item is available on GrabFood, so the GrabFood checks were skipped"
else
  call POST /orders cashier "$(order_body GRABFOOD "$GRAB_ID" 1)"
  expect "a GrabFood order needs its references" 400 EMPTY_DELIVERY_REFERENCES
  REFERENCE=$(unique)
  call POST /orders cashier "$(order_body GRABFOOD "$GRAB_ID" 1 "\"merchant_store_reference\":\"store-1\",\"external_order_reference\":\"$REFERENCE\"")"
  expect "the cashier creates a GrabFood draft" 201
  GRAB_ORDER=$(field order_id)
  call POST /orders cashier "$(order_body GRABFOOD "$GRAB_ID" 1 "\"merchant_store_reference\":\" store-1 \",\"external_order_reference\":\" $REFERENCE \"")"
  expect "the same platform order cannot be entered twice" 409 DUPLICATE_RESOURCE

  call POST "/orders/$GRAB_ORDER/confirm" cashier
  expect "confirming it" 200
  expect_field "  pays it automatically" payment_status PAID
  TICKET_ID=$(field kitchen_tickets_order.kitchen_ticket_id)
  call POST "/orders/$GRAB_ORDER/payment" cashier '{"payment_method":"CASH","amount_tendered":1000}'
  expect "a platform order cannot be paid again" 409 ORDER_ALREADY_PAID
  call POST "/orders/$GRAB_ORDER/discount" cashier '{"discount_type":"SENIOR_CITIZEN","id_number":"SC-1","holder_name":"Lola Nena"}'
  expect "a platform order cannot be discounted" 400 DISCOUNT_NOT_ALLOWED_FOR_PLATFORM
  call POST "/orders/$GRAB_ORDER/void" supervisor
  expect "a platform order cannot be voided" 400 VOID_NOT_ALLOWED_FOR_PLATFORM

  ticket_to_ready "$TICKET_ID"
  call POST "/kitchen-fulfillment/$TICKET_ID/hand-over" staff
  expect "a delivery handover needs photos" 400 EMPTY_HANDOFF_IMAGES
  call GET "/orders/$GRAB_ORDER" cashier
  expect_field "  the order is still preparing" status PREPARING
  # No photo upload here, so clear the ready ticket off the kitchen board.
  call POST "/orders/$GRAB_ORDER/cancel" supervisor '{"cancellation_reason":"E2E script cleanup"}'
  expect "the supervisor cancels the leftover GrabFood order" 200
fi

# ---------------------------------------------------------------- summary

printf '\n%s%d passed%s, ' "$GREEN" "$PASSED" "$RESET"
if [ "$SKIPPED" -gt 0 ]; then printf '%s%d skipped%s, ' "$YELLOW" "$SKIPPED" "$RESET"; fi
if [ "$FAILED" -gt 0 ]; then printf '%s%d failed%s\n' "$RED" "$FAILED" "$RESET"; exit 1; fi
printf '0 failed\n'
