@backend @unit @orders
Feature: Order drafts, state changes and line pricing

  # Jest: server/src/modules/orders/orders/tests/orders.service.spec.ts

  @UT-ORD-001
  Scenario: Save a draft with the next daily order code
    Given a valid dine-in order request and order number 12 for today
    When the draft is created
    Then it is saved with code ORD-00012, the Manila order date, the acting user and the request fields

  @UT-ORD-002
  Scenario Outline: Format the order code without truncating
    Given order number <number> for today
    When the draft is created
    Then its code is <code>
    Examples:
      | number | code       |
      | 1      | ORD-00001  |
      | 12     | ORD-00012  |
      | 99999  | ORD-99999  |
      | 123456 | ORD-123456 |

  @UT-ORD-003
  Scenario: Require both platform references for platform orders
    Given a GrabFood or Foodpanda order request missing its store or order reference
    When the draft is created
    Then the service returns EMPTY_DELIVERY_REFERENCES without taking an order number or saving

  @UT-ORD-004
  Scenario: Require a table reference for dine-in orders
    Given a dine-in order request without a table reference
    When the draft is created
    Then the service returns DINE_IN_NO_TABLE_REFERENCE without taking an order number or saving

  @UT-ORD-005
  Scenario: Accept orders that need no table reference
    Given a takeaway request, or a GrabFood request with both platform references
    When the draft is created
    Then it is saved

  @UT-ORD-006
  Scenario: Read an order with its details
    Given a saved order
    When it is read
    Then the service returns it with its lines, kitchen ticket and discount

  @UT-ORD-007
  Scenario: Report a missing order
    Given no order has the requested ID
    When it is read
    Then the service returns ORDER_NOT_FOUND

  @UT-ORD-008
  Scenario: Confirm a draft
    Given a draft without a kitchen ticket
    When it is confirmed inside a transaction
    Then only a DRAFT order is moved to CONFIRMED with its confirmation time

  @UT-ORD-009
  Scenario: Reject confirming an order that is no longer a draft
    Given a confirmed, preparing, completed or cancelled order
    When it is confirmed
    Then the service returns ORDER_NOT_CONFIRMABLE without writing

  @UT-ORD-010
  Scenario: Reject confirming a draft that already has a ticket
    Given a draft that already has a kitchen ticket
    When it is confirmed
    Then the service returns DRAFT_ORDER_HAS_TICKET without writing

  @UT-ORD-011
  Scenario: Reject confirming a missing order
    Given no order has the requested ID
    When it is confirmed
    Then the service returns ORDER_NOT_FOUND without writing

  @UT-ORD-012
  Scenario: Move an order through the kitchen
    Given a confirmed order, or a preparing order
    When the kitchen starts it, or finishes it
    Then it becomes PREPARING, or COMPLETED with its completion time

  @UT-ORD-013
  Scenario: Reject kitchen progress from the wrong status
    Given an order that is not CONFIRMED when started, or not PREPARING when finished
    When the kitchen moves it
    Then the service returns ORDER_INVALID_STATUS without writing

  @UT-ORD-014
  Scenario: Cancel a confirmed or preparing order
    Given a confirmed or preparing order
    When it is cancelled with a reason that has surrounding spaces
    Then only a CONFIRMED or PREPARING order is cancelled with the actor, the trimmed reason and the time

  @UT-ORD-015
  Scenario: Reject cancelling an order that cannot be cancelled with a reason
    Given a cancelled, completed or draft order
    When it is cancelled with a reason
    Then the service returns ORDER_ALREADY_CANCELLED, ORDER_ALREADY_COMPLETED or ORDER_IS_DRAFT without writing

  @UT-ORD-016
  Scenario: Cancel a draft
    Given a draft and an open transaction
    When the draft is cancelled
    Then it is cancelled in that transaction

  @UT-ORD-017
  Scenario: Reject cancelling a non-draft as a draft
    Given an order that is not a draft
    When it is cancelled as a draft
    Then the service returns ORDER_ALREADY_CANCELLED or ORDER_ALREADY_COMPLETED for a finished order, otherwise ORDER_NOT_DRAFT, without writing

  @UT-ORD-018
  Scenario: Mark an order paid
    Given an order and an open transaction
    When it is marked paid
    Then the order becomes PAID in that transaction

  @UT-ORD-019
  Scenario: Save the order totals
    Given an order and an open transaction
    When its subtotal and total are set
    Then both are saved in that transaction

  @UT-ORD-020
  Scenario: List orders with every filter
    Given a search, status, payment status and date range
    When orders are listed on page 2 with a limit of 5
    Then the filters are combined with AND, rows come newest first, and each status is counted without the status filter

  @UT-ORD-021
  Scenario: List orders without filters
    Given no filters
    When orders are listed
    Then every order matches and the total covers every status

  @UT-ORD-022
  Scenario: Bound the order date on one side
    Given only a to date
    When orders are listed
    Then order_date is bounded on that side only

  @UT-ORD-023
  Scenario: Reject a date range that ends before it starts
    Given a from date after the to date
    When orders are listed
    Then the service rejects the query before reading anything

  @UT-ORD-024
  Scenario: Reject a page beyond the supported offset
    Given a page whose offset exceeds a signed 32-bit integer
    When orders are listed
    Then the service rejects the query before reading anything

  @UT-ORD-025
  Scenario: List today's unpaid orders
    Given it is already December 1 in Manila while UTC is still November 30
    When today's unpaid orders are listed
    Then only confirmed, unpaid orders dated December 1 are returned, oldest first

  @UT-ORD-035
  Scenario: Mark an order refunded in the given transaction
    Given a paid order and an open transaction
    When the service marks the order refunded
    Then the repository updates the order to REFUNDED in that same transaction

  @UT-ORD-036
  Scenario Outline: Void an unpaid non-platform order
    Given an unpaid dine-in order in <status> status
    When it is voided
    Then the order is updated to VOIDED with the actor and timestamp
    Examples:
      | status    |
      | DRAFT     |
      | CONFIRMED |

  @UT-ORD-037
  Scenario Outline: Prevent platform orders from being voided
    Given a <channel> order
    When it is voided
    Then the service returns VOID_NOT_ALLOWED_FOR_PLATFORM without writing
    Examples:
      | channel   |
      | GRABFOOD  |
      | FOODPANDA |

  @UT-ORD-038
  Scenario Outline: Reject voiding orders in non-voidable or settled states
    Given an order in <state>
    When it is voided
    Then the service returns <code> without writing
    Examples:
      | state     | code                   |
      | PREPARING | ORDER_INVALID_STATUS   |
      | COMPLETED | ORDER_INVALID_STATUS   |
      | CANCELLED | ORDER_INVALID_STATUS   |
      | VOIDED    | ORDER_ALREADY_VOIDED   |
      | PAID      | ORDER_ALREADY_PAID     |
      | REFUNDED  | ORDER_ALREADY_REFUNDED |

  # Jest: server/src/modules/orders/order-items/tests/order-items.service.spec.ts

  @UT-ORD-026
  Scenario: Price a line from the menu and save it
    Given an available menu item at 189 pesos with an active recipe and a 15 peso cheese modifier
    When a dine-in line of 2 with cheese and a note is created
    Then the line is saved under the order with the item name, base price, recipe, note and modifier price

  @UT-ORD-027
  Scenario: Use the channel price when the menu item has one
    Given a menu item at 189 pesos with a 229 peso price for the order's channel
    When a line is created on that channel
    Then the line is priced at 229 pesos

  @UT-ORD-028
  Scenario: Reject an unavailable menu item
    Given an inactive or unavailable menu item
    When a line is created for it
    Then the service returns UNAVAILABLE_MENU_ITEM without saving any line

  @UT-ORD-029
  Scenario: Reject a menu item without an active recipe
    Given a menu item with no recipe or an inactive recipe
    When a line is created for it
    Then the service returns MENU_ITEM_NO_ACTIVE_RECIPE without saving any line

  @UT-ORD-030
  Scenario: Require a platform price on platform orders
    Given a menu item without a GrabFood or Foodpanda price
    When a line is created on that platform
    Then the service returns MENU_ITEM_NOT_ON_CHANNEL without saving any line

  @UT-ORD-031
  Scenario: Reject a menu item turned off for the channel
    Given a menu item whose GrabFood price is unavailable
    When a GrabFood line is created for it
    Then the service returns MENU_ITEM_UNAVAILABLE_ON_CHANNEL without saving any line

  @UT-ORD-032
  Scenario: Reject an unusable modifier
    Given a line with an inactive modifier, or a modifier the menu item does not offer
    When the line is created
    Then the service returns MODIFIER_NOT_ACTIVE or MODIFIER_NOT_ON_MENU_ITEM without saving any line

  @UT-ORD-033
  Scenario: Save no lines when a later line is invalid
    Given a valid first line and an unavailable second line
    When the lines are created
    Then the service returns UNAVAILABLE_MENU_ITEM without saving the first line

  @UT-ORD-034
  Scenario Outline: Compute the subtotal from the lines
    Given <lines>
    When the subtotal is computed
    Then it is <subtotal> pesos
    Examples:
      | lines                                                        | subtotal |
      | 2 items at 189 with a 15 modifier and 1 item at 25 with none | 433.00   |
      | 3 items at 50 with modifiers of 10 and 5                     | 195.00   |
      | 1 item at 0.10 and 1 item at 0.20                            | 0.30     |
      | no lines                                                     | 0.00     |
