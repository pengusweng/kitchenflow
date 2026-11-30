@backend @integration @discounts
Feature: Senior citizen and PWD discounts against PostgreSQL

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  @IT-DSC-001
  Scenario: Discount a takeaway order, then pay the discounted total
    Given a confirmed takeaway order with a subtotal of 250 pesos
    When a cashier applies a senior citizen discount with a padded ID number and name
    Then the response is 201 with the trimmed holder details, a VAT exemption of 26.79, a discount of 44.64 and a total of 178.57
    And reading the order shows the subtotal, the new total and the discount
    And tendering 150 is rejected as INSUFFICIENT_AMOUNT_TENDERED while tendering 200 records a payment of 178.57 and marks the order PAID
    And a second discount after payment is rejected as ORDER_ALREADY_PAID, leaving one discount saved

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  @IT-DSC-002
  Scenario: Reject invalid discount requests
    Given a draft, a confirmed takeaway order and a confirmed GrabFood order
    When discounts are requested with an unknown type, a blank ID number, a blank name, an extra field, an invalid order UUID, by kitchen staff, for the draft and for the GrabFood order
    Then each returns 400, 403, ORDER_NOT_CONFIRMED or DISCOUNT_NOT_ALLOWED_FOR_PLATFORM
    And no discount is saved and the confirmed order's total stays 250

  # Jest: server/src/modules/orders/orders/tests/orders.http.spec.ts
  @IT-DSC-003
  Scenario: Payment reads carry the order's discount
    Given a confirmed takeaway order with a PWD discount paid in cash and a confirmed takeaway order paid without one
    When a supervisor reads the discounted payment by order, the plain payment by ID and the payment list
    Then the discounted payment shows its type, holder name, VAT exemption of 26.79 and discount of 44.64 without the ID number
    And the plain payment shows discount null
