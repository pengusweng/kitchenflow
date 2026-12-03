@backend @integration @payments
Feature: Payment HTTP contracts

  @IT-PAY-001
  Scenario: Records a payment for an order
    Given a valid payment body with an amount tendered and a padded payment reference
    When a payment is posted to /orders/{id}/payment
    Then pass the order ID, session user and trimmed body to order-flow and return 201

  @IT-PAY-002
  Scenario: Rejects an invalid payment body
    Given an invalid payment body, including one that sends an amount
    When a payment is posted to /orders/{id}/payment
    Then reject it with 400 before the service

  @IT-PAY-003
  Scenario: Rejects a malformed order ID on create
    Given an order ID that is not a UUID
    When a payment is posted for it
    Then reject it with 400 before the service

  @IT-PAY-004
  Scenario Outline: Returns service errors unchanged on create
    Given the service rejects with <status> and <code>
    When a payment is posted to /orders/{id}/payment
    Then return <status> with <code>
    Examples:
      | status | code                         |
      | 404    | ORDER_NOT_FOUND              |
      | 400    | INSUFFICIENT_AMOUNT_TENDERED |
      | 400    | AMOUNT_TENDERED_MISMATCH     |

  @IT-PAY-005
  Scenario: Allows cashiers, supervisors and superadmins to record payments
    Given a cashier, supervisor or superadmin session
    When a payment is posted to /orders/{id}/payment
    Then return 201

  @IT-PAY-006
  Scenario: Denies other roles from recording payments
    Given a session whose role is not cashier, supervisor or superadmin
    When a payment is posted to /orders/{id}/payment
    Then return 403 without calling the service

  @IT-PAY-007
  Scenario: Lists payments with parsed filters
    Given page, limit, method, order channel, status, receiver, date, search and sort filters
    When payments are listed
    Then pass the parsed query to the service and return 200

  @IT-PAY-008
  Scenario: Rejects an invalid list query
    Given an invalid list query
    When payments are listed
    Then reject it with 400 before the service

  @IT-PAY-009
  Scenario: Gets the payment for an order
    Given an order ID
    When its payment is fetched
    Then look it up by order_id and return 200

  @IT-PAY-010
  Scenario: Gets a payment by its ID
    Given a payment ID
    When the payment is fetched
    Then look it up by payment_id and return 200

  @IT-PAY-011
  Scenario: Rejects a malformed ID on reads
    Given an ID that is not a UUID
    When a payment is fetched by order or by ID
    Then reject it with 400 before the service

  @IT-PAY-012
  Scenario: Returns 404 when no payment matches
    Given the service reports PAYMENT_NOT_FOUND
    When a payment is fetched by order or by ID
    Then return 404 with PAYMENT_NOT_FOUND

  @IT-PAY-013
  Scenario: Allows supervisors and superadmins to read payments
    Given a supervisor or superadmin session
    When payments are listed or fetched
    Then return 200 for every read endpoint

  @IT-PAY-014
  Scenario: Denies cashiers and other roles from reading payments
    Given a session whose role is not supervisor or superadmin
    When payments are listed or fetched
    Then return 403 for every read endpoint without calling the service

  @IT-PAY-015
  Scenario: Rolls back a failed cashier payment and allows retry
    Given a confirmed unpaid order with a kitchen ticket
    When the cashier submits a cash payment and the transaction fails after marking the order paid
    Then the payment and paid status are rolled back and the kitchen ticket stays unchanged
    And a retry records the correct total and tendered amount and marks the order paid

  @IT-PAY-016
  Scenario: Settles a preparing order without interrupting the kitchen
    Given a kitchen ticket in preparation and an order on the cashier's unpaid list
    When kitchen staff try to pay the order and the cashier then submits a card payment
    Then the kitchen request is forbidden and the cashier payment removes the order from the unpaid list
    And a duplicate payment is rejected
    And the same kitchen ticket can advance to for checking while the order remains paid
