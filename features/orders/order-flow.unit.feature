@backend @unit @orders
Feature: Order flow transactions

  # Jest: server/src/modules/orders/order-flow/tests/order-flow.service.spec.ts

  @UT-OFL-001
  Scenario: Create a draft with its lines and totals together
    Given a dine-in order request with one line
    When the order is created
    Then one transaction saves the draft, prices and saves its lines, and sets its subtotal and total to the lines' sum

  @UT-OFL-002
  Scenario: Save nothing when a line is rejected
    Given an order request whose line is rejected
    When the order is created
    Then no totals are saved and the transaction does not commit

  @UT-OFL-003
  Scenario: Confirm an order and notify the kitchen after commit
    Given a dine-in draft
    When it is confirmed
    Then one transaction confirms it and creates its ticket without a payment, and the kitchen is notified after the commit

  @UT-OFL-004
  Scenario: Record the platform payment when confirming a platform order
    Given a GrabFood or Foodpanda draft
    When it is confirmed
    Then its platform payment is recorded in the same transaction

  @UT-OFL-005
  Scenario: Do not notify the kitchen when confirmation fails
    Given a draft whose ticket cannot be created
    When it is confirmed
    Then the error is returned and the kitchen is not notified

  @UT-OFL-006
  Scenario: Cancel a draft on its own
    Given a draft without a kitchen ticket
    When it is cancelled with a reason
    Then only the draft is cancelled and the reason is ignored

  @UT-OFL-007
  Scenario: Cancel an order together with its ticket
    Given an order with a kitchen ticket
    When it is cancelled with a reason
    Then one transaction cancels the ticket and the order, and the kitchen is notified after the commit

  @UT-OFL-008
  Scenario: Require a reason once the order has a ticket
    Given an order with a kitchen ticket
    When it is cancelled without a reason
    Then the service returns CANCELLATION_REASON_REQUIRED without cancelling anything or notifying the kitchen

  @UT-OFL-009
  Scenario: Record a cashier payment in its own transaction
    Given a confirmed order
    When a cashier pays it
    Then the payment is recorded inside one transaction

  @UT-OFL-010
  Scenario: Apply a discount in its own transaction
    Given a confirmed order
    When a PWD discount is applied
    Then the discount is applied inside one transaction

  @UT-OFL-011
  Scenario: Reject a finished order by its own state
    Given a completed order whose ticket was handed over
    When it is cancelled with a reason
    Then the service returns ORDER_ALREADY_COMPLETED without touching the ticket or notifying the kitchen

  @UT-OFL-012
  Scenario: Validate the order and refund its payment in one transaction
    Given an existing paid order
    When it is refunded with a reason
    Then one transaction validates the order exists and refunds its payment

  @UT-OFL-013
  Scenario: Stop before refunding when the order does not exist
    Given no order matches the requested ID
    When a refund is requested
    Then the service returns ORDER_NOT_FOUND without calling payments or committing

  @UT-OFL-014
  Scenario: Do not commit when refunding the payment fails
    Given an order whose payment refund fails
    When a refund is requested
    Then the error is returned and the transaction does not commit

  @UT-OFL-015
  Scenario: Void a draft without a ticket on its own
    Given a draft without a kitchen ticket
    When it is voided
    Then one transaction voids the order without touching tickets or notifying the kitchen

  @UT-OFL-016
  Scenario: Void an order together with its kitchen ticket
    Given a confirmed order with a kitchen ticket
    When it is voided
    Then one transaction voids the ticket and the order, and the kitchen is notified after the commit

  @UT-OFL-017
  Scenario: Reject a platform or non-voidable order before touching its ticket
    Given a GrabFood order with a kitchen ticket
    When it is voided
    Then the service returns VOID_NOT_ALLOWED_FOR_PLATFORM without voiding the ticket or notifying the kitchen

  @UT-OFL-018
  Scenario: Stop when voiding the kitchen ticket fails
    Given a confirmed order whose ticket cannot be voided
    When it is voided
    Then the order is not voided, the transaction does not commit, and the kitchen is not notified
