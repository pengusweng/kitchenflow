@backend @integration @orders
Feature: Additional orders integration coverage
  Feature ID: FEAT-ORD-IT-ADDITIONAL
  Requirement ID: FR-ORD-001

  @IT-ORD-048
  Scenario: Create and confirm one order with items from multiple brands
    Test Case ID: IT-ORD-048
    Given active menu items from two active brands with different prices
    When one mixed-brand draft is created and confirmed
    Then both lines keep their own price and recipe and the total covers both
    And confirming again returns 409 ORDER_NOT_CONFIRMABLE with exactly one kitchen ticket

  @IT-ORD-049
  Scenario: Reject an item from an inactive brand
    Test Case ID: IT-ORD-049
    Given a cart contains an item belonging to an inactive brand
    When the mixed-brand order is submitted
    Then the request returns 404 MENU_ITEM_NOT_FOUND without creating an order

  As a backend maintainer,
  I want the orders behavior documented alongside its executable tests,
  So that each result can be traced to its preconditions, action, and expected outcome.

  Parameterized Jest cases share a scenario; each report entry retains the executed
  Jest name and its concrete parameter values.

  # Jest: server/src/modules/orders/orders/catalog-orders.http.spec.ts
  # Context: Catalog and orders PostgreSQL integration (IT-MCH / IT-ORD / IT-ASSET)
  @IT-ORD-019
  Scenario: Persists failed PIN attempts across different protected endpoints and enforces cooldown
    Test Case ID: IT-ORD-019
    Given an employee repeatedly supplies an incorrect PIN across protected endpoints
    When failed attempts reach the cooldown threshold
    Then attempts persist across endpoints, writes remain blocked, and a later valid attempt clears the lock after cooldown

  # Jest: server/src/modules/orders/orders/catalog-orders.http.spec.ts
  # Context: Catalog and orders PostgreSQL integration (IT-MCH / IT-ORD / IT-ASSET)
  @IT-ORD-020
  Scenario: Keeps reads and availability changes usable without an action PIN
    Test Case ID: IT-ORD-020
    Given an authenticated permitted employee without an action PIN
    When menu reads or availability changes are requested
    Then the operations succeed without a PIN

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-021
  Scenario: Assigns consecutive daily codes across channels and keeps cancelled draft numbers
    Test Case ID: IT-ORD-021
    Given orders are created across multiple channels on one Manila date
    When drafts are created and one is cancelled
    Then ORD- codes increase consecutively and cancelled draft numbers are not reused

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-022
  Scenario: Shares one daily sequence across brands
    Test Case ID: IT-ORD-022
    Given an order for one brand's item
    When an order for another brand's item is created
    Then it takes the next number in the same daily sequence

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-023
  Scenario: Assigns different codes to simultaneous creates
    Test Case ID: IT-ORD-023
    Given four orders are created concurrently
    When creation completes
    Then each order has a distinct code and the numbers are the next four in sequence

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-026
  Scenario: Continues a seeded counter for today's date
    Test Case ID: IT-ORD-026
    Given today's counter is seeded ahead of the last order number
    When an order is created
    Then it takes the seeded number plus one and its padded ORD- code

  # Jest: server/src/modules/orders/orders/catalog-orders.http.spec.ts
  # Context: Daily order code migration
  @IT-ORD-027
  Scenario: Backfills Manila dates deterministically and seeds each brand/date counter
    Test Case ID: IT-ORD-027
    Given legacy orders span brands and Manila dates
    When the daily order code migration is applied
    Then dates and numbers are backfilled deterministically and each brand and date receives a valid counter

  # Jest: server/src/modules/orders/orders/catalog-orders.http.spec.ts
  # Context: User brand removal migration
  @IT-ORD-028
  Scenario: Drops assignments while preserving users, brands, and sessions
    Test Case ID: IT-ORD-028
    Given legacy users have brand assignments and active sessions
    When the user brand removal migration is applied
    Then assignments are removed while users, brands, and sessions are preserved

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Cancel order HTTP API
  @IT-ORD-029
  Scenario: Allow permitted cancellation roles and use the session actor
    Test Case ID: IT-ORD-029
    Given an authenticated supervisor or superadmin and a valid cancellation body
    When POST /orders/{id}/cancel is called
    Then the response is 200 and order-flow receives the order ID, the session actor and the body

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Cancel order HTTP API
  @IT-ORD-030
  Scenario: Reject invalid or extra cancellation fields
    Test Case ID: IT-ORD-030
    Given a blank, non-string or over-long reason, or an extra field
    When POST /orders/{id}/cancel is called
    Then the response is 400 before calling the cancellation service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Cancel order HTTP API
  @IT-ORD-031
  Scenario: Requires authentication
    Test Case ID: IT-ORD-031
    Given no authenticated session
    When POST /orders/{id}/cancel is called
    Then the response is 401

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Cancel order HTTP API
  @IT-ORD-032
  Scenario: Rejects other roles
    Test Case ID: IT-ORD-032
    Given a cashier or another role without order cancellation permission
    When POST /orders/{id}/cancel is called
    Then the response is 403

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Cancel order HTTP API
  @IT-ORD-033
  Scenario: Returns 404 for a missing order
    Test Case ID: IT-ORD-033
    Given the cancellation service reports a missing order
    When POST /orders/{id}/cancel is called
    Then the response is 404

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Cancel order HTTP API
  @IT-ORD-034
  Scenario: Rejects malformed order IDs
    Test Case ID: IT-ORD-034
    Given a malformed order UUID
    When POST /orders/{id}/cancel is called
    Then the response is 400 before calling the cancellation service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Order detail HTTP API
  @IT-ORD-035
  Scenario: Allow order and kitchen roles to read an order
    Test Case ID: IT-ORD-035
    Given an authenticated cashier, supervisor, superadmin, kitchen head, or kitchen staff
    When an order is requested by UUID
    Then the response is 200 with the order from the service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Order detail HTTP API
  @IT-ORD-036
  Scenario: Requires authentication to read an order
    Test Case ID: IT-ORD-036
    Given no authenticated session
    When an order is requested by UUID
    Then the response is 401

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Order detail HTTP API
  @IT-ORD-037
  Scenario: Rejects roles without order read permission
    Test Case ID: IT-ORD-037
    Given a role without order read permission
    When an order is requested by UUID
    Then the response is 403 before calling the orders service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Order detail HTTP API
  @IT-ORD-038
  Scenario: Returns 404 for a missing order on read
    Test Case ID: IT-ORD-038
    Given the orders service reports a missing order
    When an order is requested by UUID
    Then the response is 404

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Order detail HTTP API
  @IT-ORD-039
  Scenario: Rejects a malformed order ID on read
    Test Case ID: IT-ORD-039
    Given a malformed order UUID
    When an order is requested by UUID
    Then the response is 400 before calling the orders service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-043
  Scenario: Lists orders with filters and per-status counts from the database
    Test Case ID: IT-ORD-043
    Given a draft order and a confirmed, paid order
    When GET /orders is called with status, payment status, code search and date range filters
    Then rows are newest first without lines and match each filter
    And per-status counts ignore the status filter, an old date range returns nothing, and from after to returns 400

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-044
  Scenario: Allow order roles to list orders
    Test Case ID: IT-ORD-044
    Given an authenticated supervisor, cashier, or superadmin
    When GET /orders is called with every filter
    Then the response is 200 and the service receives the typed query with the search trimmed

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-045
  Scenario: Requires authentication to list orders
    Test Case ID: IT-ORD-045
    Given no authenticated session
    When GET /orders is called
    Then the response is 401

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-046
  Scenario: Rejects roles without order list permission
    Test Case ID: IT-ORD-046
    Given a role other than supervisor, cashier, or superadmin
    When GET /orders is called
    Then the response is 403 before calling the orders service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-047
  Scenario: Rejects invalid or unknown list query parameters
    Test Case ID: IT-ORD-047
    Given an invalid status, payment status, date, search, page or limit, or an unknown parameter such as brand_id
    When GET /orders is called
    Then the response is 400 before calling the orders service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-050
  Scenario: Lists today's unpaid orders from the database
    Test Case ID: IT-ORD-050
    Given a draft, two confirmed unpaid orders, a paid order, a cancelled unpaid order and an unpaid order from another date
    When GET /orders/unpaid/today is called, then with an order code search
    Then of these orders only the two confirmed unpaid ones from today are returned, oldest first, without lines
    And a trimmed, case-insensitive code search finds one order

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-059
  Scenario: Leaves cancelled and voided orders out of the unpaid filter
    Test Case ID: IT-ORD-059
    Given a confirmed unpaid order, a cancelled unpaid order and a voided unpaid order
    When GET /orders is called with payment_status=UNPAID, alone and with status=CANCELLED or status=VOIDED
    Then only the open order is returned and the CANCELLED and VOIDED counts are zero
    And without the payment filter the cancelled and voided orders are still listed under their own status

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-051
  Scenario: Restricts today's unpaid orders to order roles
    Test Case ID: IT-ORD-051
    Given an authenticated user of any role
    When GET /orders/unpaid/today is called
    Then supervisors, cashiers and superadmins get 200 and every other role gets 403 without calling the service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-052
  Scenario: Requires authentication to list today's unpaid orders
    Test Case ID: IT-ORD-052
    Given no authenticated session
    When GET /orders/unpaid/today is called
    Then the response is 401

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-053
  Scenario: Passes today's unpaid orders query to the service
    Test Case ID: IT-ORD-053
    Given an authenticated supervisor, cashier, or superadmin
    When GET /orders/unpaid/today is called with page, limit and search
    Then the response is 200 and the service receives the typed query with the search trimmed

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: All orders HTTP API
  @IT-ORD-054
  Scenario: Rejects invalid or unknown query parameters for today's unpaid orders
    Test Case ID: IT-ORD-054
    Given an invalid page, limit or search, or a filter the endpoint does not accept
    When GET /orders/unpaid/today is called
    Then the response is 400 before calling the orders service

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-055
  Scenario: Ignores a payment status sent by an old client on confirmation
    Test Case ID: IT-ORD-055
    Given a takeaway draft and a request body with payment_status PAID
    When POST confirm is called
    Then the response is 200, the order is CONFIRMED and still UNPAID, and no payment is saved

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  # Context: Orders HTTP endpoints (PostgreSQL integration)
  @IT-ORD-056
  Scenario Outline: Pays platform orders on confirmation
    Test Case ID: IT-ORD-056
    Given a <channel> draft with a channel price
    When POST confirm is called by a cashier
    Then the order is PAID and a PLATFORM_SETTLED payment for the total is saved with the platform order reference, received by that cashier
    Examples:
      | channel   |
      | GRABFOOD  |
      | FOODPANDA |

  # Jest: server/src/database/tests/migrations.integration.spec.ts
  # Context: Order brand removal migration
  @IT-ORD-057
  Scenario: Merges per-brand order numbers into one daily sequence
    Test Case ID: IT-ORD-057
    Given orders and counters from two brands on the same Manila date
    When the order brand removal migration is applied
    Then each date's orders are renumbered oldest first, their order codes are kept, and each date gets one counter at its last number
    And orders and counters no longer have a brand, and a repeated number on one date is rejected

  # Jest: server/src/database/tests/migrations.integration.spec.ts
  # Context: Order status and username migration
  @IT-ORD-058
  Scenario: Drops kitchen-stage order statuses and limits usernames
    Test Case ID: IT-ORD-058
    Given orders in REWORKING, CHECKING and READY and a 16-character username
    When the order status and username migration is applied
    Then those orders become PREPARING, the status enum no longer has those values, and new orders still default to DRAFT
    And a 17-character username is rejected
