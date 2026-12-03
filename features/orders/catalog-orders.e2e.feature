@backend @e2e @robot
Feature: Catalog and order workflows through a running API
  Executable Given When Then steps are in robot/tests/catalog_orders_e2e.robot.
  Each test uses a unique menu item and real logins for isolated fixture users.

  @E2E-MCH-001
  Scenario: Persist the platform channel lifecycle
    Given a superadmin has created a unique menu item and GrabFood override
    When the superadmin changes its price to 150
    Then a subsequent read returns 150
    When the superadmin deactivates and reactivates the override
    Then a subsequent read returns an available channel

  @E2E-ORD-001
  Scenario: Cashier completes an order
    Given a cashier resolves a menu item code into a unique takeaway order payload
    When the cashier creates it and then confirms it
    Then the draft has an ORD- code and the confirmation returns that order in confirmed state
    And a queued ticket with a numeric ticket number is returned
    And the saved line price is 100 without recipe instructions

  @E2E-ORD-002
  Scenario: Reject a second confirmation
    Given an already confirmed order
    When the cashier confirms it again
    Then the response is 409 ORDER_NOT_CONFIRMABLE
    And a read still returns the confirmed order with its original ticket

  @E2E-ORD-003
  Scenario: Reject normalized duplicate platform references
    Given a saved GrabFood draft for an item with a GrabFood price
    When another order is submitted with whitespace around the same store and external references
    Then the response status is 409

  @E2E-MCH-002
  Scenario: Supervisors can inspect channels but not change them
    Given a superadmin created a GrabFood override at 120 pesos
    When a supervisor reads it and tries to update it to 999 pesos
    Then the read returns 200 and the update returns 403
    And the superadmin still reads an available channel at 120 pesos

  @E2E-ASSET-001 @storage
  Scenario: Persist and download an associated image
    Given a configured test storage bucket and a unique menu item
    When the superadmin attaches a valid PNG
    Then a subsequent menu read returns the stored object key
    And an owner download URL retrieves a nonempty PNG from storage
