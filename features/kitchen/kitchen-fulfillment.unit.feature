@backend @unit @kitchen
Feature: Kitchen fulfillment handover responses

  @UT-KFUL-009
  Scenario Outline: Suppress board notifications when commit fails
    Given <operation> completes its service writes inside a transaction
    When the transaction owner reports a commit failure
    Then the error propagates and no kitchen board notification is published

    Examples:
      | operation |
      | prepare   |
      | check     |
      | pass      |
      | reject    |
      | handOver  |

  @UT-KFUL-001
  Scenario Outline: Return the final ticket state after handover
    Given a ready ticket belonging to a preparing <channel> order
    When the order is completed and its ticket is handed over in one transaction
    Then the returned completed order and separate ticket both contain the final handed-over ticket state and timestamps

    Examples:
      | channel   |
      | DINE_IN   |
      | TAKEAWAY  |
      | GRABFOOD  |
      | FOODPANDA |

  @UT-KFUL-007
  Scenario: Record rejected portions before failing QC and starting rework
    Given an in-progress QC attempt with rejected portions
    When the assigned checker rejects the attempt
    Then rejection records the failed attempt and reworking ticket use the same transaction in that order

  @UT-KFUL-008
  Scenario: Stop rejection when a portion cannot be recorded
    Given recording a rejected portion fails
    When the checker rejects the attempt
    Then the failure propagates before QC or ticket status updates
