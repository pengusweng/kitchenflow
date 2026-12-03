@backend @integration @postgresql @orders
Feature: Order validation and transactional persistence

  @IT-ORD-001
  Scenario Outline: Reject invalid create payloads without persistence
    Given an authenticated cashier and <invalidInput>
    When the order is posted
    Then the response status is 400
    And no order is inserted and no order number is taken
    Examples:
      | invalidInput               |
      | a client-supplied order ID |
      | an empty line list         |
      | 101 lines                  |
      | an unknown field           |
      | a client-supplied code     |
      | quantity zero              |
      | quantity negative one      |
      | quantity 1.5               |
      | quantity 10000             |
      | duplicate modifiers        |
      | 101 modifiers              |

  @IT-ORD-002
  Scenario Outline: Reject a malformed order ID on order actions
    Given a persisted draft
    When <operation> receives an invalid order UUID
    Then the request returns 400
    And the stored draft and its lines remain unchanged
    Examples:
      | operation |
      | confirm   |
      | cancel    |
      | payment   |
      | discount  |

  @IT-ORD-003
  Scenario Outline: Limit order creation to order roles
    Given a <user> session
    When an order is created
    Then the response status is <status>
    Examples:
      | user                 | status |
      | supervisor           | 201    |
      | cashier              | 201    |
      | superadmin           | 201    |
      | another supervisor   | 201    |
      | kitchen head         | 403    |
      | kitchen staff        | 403    |
      | unauthenticated user | 401    |

  @IT-ORD-004
  Scenario: Confirm a draft into a queued ticket without exposing recipe notes
    Given a GrabFood draft with an extra-rice modifier and a 120 peso override
    Then its line is already priced at 120 pesos with its recipe
    When the cashier confirms it
    Then a confirmed order and one queued ticket with the order code are saved
    And the modifier name and price are kept on the line
    And the HTTP response omits the restricted recipe notes

  @IT-ORD-005
  Scenario: Concurrent confirmations create one ticket
    Given a persisted draft
    When two confirmations are sent concurrently
    Then one returns 200 and the other fails with 404 or 409
    And exactly one ticket exists for the order

  @IT-ORD-006
  Scenario: Roll back a confirmation when its ticket cannot be created
    Given a persisted draft
    And ticket creation is configured to fail once after the order is confirmed
    When the order is confirmed
    Then the response is 500
    And the saved order equals its pre-confirmation state with no ticket
    And a retried confirmation succeeds with one ticket

  @IT-ORD-007
  Scenario: Keep the draft price when the menu price changes
    Given a GrabFood draft created at a 120 peso override
    When the override changes to 150 pesos before confirmation
    Then confirmation keeps the line at 120 pesos and the total at 290 pesos

  @IT-ORD-009
  Scenario Outline: Require both platform references before persistence
    Given a <channel> create with either reference omitted, null, empty or whitespace
    When the cashier posts the order
    Then the response status is 400
    And no order is inserted and no order number is taken
    Examples:
      | channel   |
      | GRABFOOD  |
      | FOODPANDA |

  @IT-ORD-015
  Scenario: Concurrent confirmations get unique ticket numbers
    Given two persisted drafts
    When both are confirmed simultaneously
    Then both return 200
    And exactly two tickets with distinct numbers are persisted

  @IT-ORD-016
  Scenario: Roll back a new order when its totals cannot be saved
    Given order creation fails after the order and its lines are inserted
    When the failure is propagated
    Then no order or line remains and no order number is taken
    And a retried create takes the next order number

  @IT-ORD-017
  Scenario: Roll back a platform confirmation when its payment fails
    Given a GrabFood draft
    And recording its platform payment is configured to fail once
    When the order is confirmed
    Then the response is 500
    And the saved order equals its pre-confirmation state with no payment
    When confirmation is retried
    Then the order is PAID with one ticket and one payment
