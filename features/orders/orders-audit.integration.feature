@backend @integration @orders @audit
Feature: Orders audit logging
  Feature ID: FEAT-ORD-IT-AUDIT
  Requirement ID: NFR-006

  As an owner,
  I want order creation, confirmation, discounts, payments and cancellation audited,
  So that every order's lifecycle can be traced to the staff member who acted.

  # Jest: server/src/modules/orders/orders/tests/orders-audit.http.spec.ts
  # Context: Orders audit logging
  @IT-ORD-040
  Scenario: Audit each order action against its record
    Test Case ID: IT-ORD-040
    Given a cashier and a supervisor
    When an order is created, confirmed, discounted and paid by the cashier, then cancelled by the supervisor
    Then ORDER_CREATED, ORDER_CONFIRMED and ORDER_CANCELLED SUCCESS rows name the order
    And the ORDER_DISCOUNT_APPLIED and PAYMENT_CREATED SUCCESS rows name the discount and the payment

  # Jest: server/src/modules/orders/orders/tests/orders-audit.http.spec.ts
  # Context: Orders audit logging
  @IT-ORD-041
  Scenario: Audit order conflicts
    Test Case ID: IT-ORD-041
    Given an order that is no longer a draft and an order that is already paid
    When the first is confirmed and the second is paid
    Then FAILED rows record ORDER_NOT_CONFIRMABLE and ORDER_ALREADY_PAID

  # Jest: server/src/modules/orders/orders/tests/orders-audit.http.spec.ts
  # Context: Orders audit logging
  @IT-ORD-042
  Scenario: Audit role denials but not routine order reads
    Test Case ID: IT-ORD-042
    Given a cashier listing orders and kitchen staff viewing and creating one
    When the order endpoints are called
    Then only the kitchen staff creation produces an ORDER_CREATED DENIED row with ACCESS_DENIED
