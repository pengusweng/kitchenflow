import { describe, expect, test } from "vitest";
import {
  ageTone,
  elapsedMs,
  countFlagged,
  filterTickets,
  flagReason,
  formatElapsed,
  formatGap,
  hasQcHistory,
  qcSummary,
  type QcAttempt,
  type QcStatus,
  showsHandoffPhotos,
  stageStartedAt,
  ticketTimeline,
  totalElapsedMs,
  type KitchenTicket,
  type TicketStage,
} from "./tickets";

const NOW = Date.parse("2026-11-23T08:00:00.000Z");
const MIN = 60_000;

function attempt(number: number, status: QcStatus): QcAttempt {
  const at = new Date(NOW - (10 - number) * MIN).toISOString();
  return {
    id: `qc-${number}`,
    number,
    status,
    checker: "Ana Santos",
    startedAt: at,
    completedAt: status === "IN_PROGRESS" ? null : at,
    rejections: [],
  };
}

function ticket(
  number: string,
  sentMsAgo: number,
  stage: TicketStage = "PREPARING",
  extra: Partial<KitchenTicket> = {},
) {
  const sent = new Date(NOW - sentMsAgo).toISOString();
  return {
    id: number,
    number,
    orderCode: `ORD-${number}`,
    stage,
    orderSentAt: sent,
    createdAt: sent,
    acknowledgedAt: null,
    preparationStartedAt: null,
    readyAt: null,
    handedOverAt: null,
    channel: "DINE_IN",
    qcFailureCount: 0,
    items: [],
    ...extra,
  } satisfies KitchenTicket;
}

describe("flagReason", () => {
  test("turns late at exactly 15 minutes", () => {
    expect(flagReason(ticket("T-1", 15 * MIN - 1000), NOW)).toBeNull();
    expect(flagReason(ticket("T-1", 15 * MIN), NOW)).toBe("late");
  });

  test("rework is flagged however fresh it is", () => {
    expect(flagReason(ticket("T-2", MIN, "REWORKING"), NOW)).toBe("rework");
  });

  test("waiting for QC is only a recheck after a failed attempt", () => {
    expect(flagReason(ticket("T-3", MIN, "FOR_CHECKING"), NOW)).toBeNull();
    expect(flagReason(ticket("T-3", MIN, "FOR_CHECKING", { qcFailureCount: 1 }), NOW)).toBe("recheck");
  });

  test("lateness wins over rework", () => {
    expect(flagReason(ticket("T-4", 20 * MIN, "REWORKING"), NOW)).toBe("late");
  });
});

describe("per-stage timer reset", () => {
  const ago = (ms: number) => new Date(NOW - ms).toISOString();

  test("resets elapsed time and the 15-minute flag on every open stage transition", () => {
    const acknowledged = ticket("T-10", 20 * MIN, "ACKNOWLEDGED", {
      acknowledgedAt: ago(2 * MIN),
      modifiedAt: ago(2 * MIN),
    });
    expect(stageStartedAt(acknowledged)).toBe(ago(2 * MIN));
    expect(elapsedMs(acknowledged, NOW)).toBe(2 * MIN);
    expect(totalElapsedMs(acknowledged, NOW)).toBe(20 * MIN);
    expect(flagReason(acknowledged, NOW)).toBeNull();

    const preparing = ticket("T-11", 25 * MIN, "PREPARING", {
      acknowledgedAt: ago(20 * MIN),
      preparationStartedAt: ago(4 * MIN),
      modifiedAt: ago(4 * MIN),
    });
    expect(elapsedMs(preparing, NOW)).toBe(4 * MIN);
    expect(ageTone(elapsedMs(preparing, NOW))).toBe("normal");
    expect(flagReason(preparing, NOW)).toBeNull();

    const forChecking = ticket("T-12", 25 * MIN, "FOR_CHECKING", {
      acknowledgedAt: ago(20 * MIN),
      preparationStartedAt: ago(18 * MIN),
      modifiedAt: ago(3 * MIN),
    });
    expect(elapsedMs(forChecking, NOW)).toBe(3 * MIN);
    expect(flagReason(forChecking, NOW)).toBeNull();

    const checking = ticket("T-13", 30 * MIN, "CHECKING", {
      acknowledgedAt: ago(25 * MIN),
      preparationStartedAt: ago(20 * MIN),
      modifiedAt: ago(11 * MIN),
    });
    expect(elapsedMs(checking, NOW)).toBe(11 * MIN);
    expect(ageTone(elapsedMs(checking, NOW))).toBe("caution");
    expect(flagReason(checking, NOW)).toBeNull();

    const ready = ticket("T-14", 35 * MIN, "READY", {
      acknowledgedAt: ago(30 * MIN),
      preparationStartedAt: ago(25 * MIN),
      readyAt: ago(1 * MIN),
      modifiedAt: ago(1 * MIN),
    });
    expect(elapsedMs(ready, NOW)).toBe(1 * MIN);
    expect(flagReason(ready, NOW)).toBeNull();
  });

  test("rework stays flagged as rework until 15 minutes pass in rework, then turns late", () => {
    const freshRework = ticket("T-15", 25 * MIN, "REWORKING", {
      preparationStartedAt: ago(20 * MIN),
      modifiedAt: ago(5 * MIN),
      qcFailureCount: 1,
    });
    expect(elapsedMs(freshRework, NOW)).toBe(5 * MIN);
    expect(flagReason(freshRework, NOW)).toBe("rework");

    const staleRework = ticket("T-16", 35 * MIN, "REWORKING", {
      preparationStartedAt: ago(30 * MIN),
      modifiedAt: ago(15 * MIN),
      qcFailureCount: 1,
    });
    expect(elapsedMs(staleRework, NOW)).toBe(15 * MIN);
    expect(flagReason(staleRework, NOW)).toBe("late");
  });

  test("turns late again if a ticket stays 15 minutes in the new stage", () => {
    const stuckInReady = ticket("T-17", 40 * MIN, "READY", {
      readyAt: ago(15 * MIN),
      modifiedAt: ago(15 * MIN),
    });
    expect(elapsedMs(stuckInReady, NOW)).toBe(15 * MIN);
    expect(flagReason(stuckInReady, NOW)).toBe("late");
  });

  test("filterTickets ranks unflagged open tickets by longest time in their current stage", () => {
    const olderOrderFreshStage = ticket("T-20", 30 * MIN, "READY", { readyAt: ago(2 * MIN) });
    const newerOrderLongerStage = ticket("T-21", 12 * MIN, "PREPARING", { preparationStartedAt: ago(11 * MIN) });
    expect(
      filterTickets([olderOrderFreshStage, newerOrderLongerStage], { search: "", stage: undefined }, NOW).map(
        (t) => t.number,
      ),
    ).toEqual(["T-21", "T-20"]);
  });
});

test("ageTone is amber from 10 minutes and red from 15", () => {
  expect(ageTone(10 * MIN - 1)).toBe("normal");
  expect(ageTone(10 * MIN)).toBe("caution");
  expect(ageTone(15 * MIN)).toBe("late");
});

test("formatElapsed pads seconds and adds hours past the hour", () => {
  expect(formatElapsed(7 * MIN + 5000)).toBe("7:05");
  expect(formatElapsed(27 * MIN + 32_000)).toBe("27:32");
  expect(formatElapsed(62 * MIN + 9000)).toBe("1:02:09");
});

describe("filterTickets", () => {
  const tickets = [
    ticket("T-010", 2 * MIN),
    ticket("T-011", 9 * MIN),
    ticket("T-012", 3 * MIN, "REWORKING"),
    ticket("T-013", 16 * MIN),
    ticket("T-014", 4 * MIN, "QUEUED", { orderCode: "ORD-00042" }),
  ];
  const none = { search: "", stage: undefined };

  test("flagged first, then whoever has waited longest", () => {
    expect(filterTickets(tickets, none, NOW).map((t) => t.number)).toEqual([
      "T-013",
      "T-012",
      "T-011",
      "T-014",
      "T-010",
    ]);
  });

  test("searches the ticket number and the order code", () => {
    expect(filterTickets(tickets, { ...none, search: "ord-00042" }, NOW).map((t) => t.number)).toEqual(["T-014"]);
    expect(filterTickets(tickets, { ...none, search: "t-012" }, NOW).map((t) => t.number)).toEqual(["T-012"]);
  });

  test("narrows by stage", () => {
    expect(filterTickets(tickets, { ...none, stage: "REWORKING" }, NOW)).toHaveLength(1);
  });

  test("counts the tickets that need attention", () => {
    expect(countFlagged(tickets, NOW)).toBe(2);
  });
});

describe("ticketTimeline", () => {
  test("lists every step, with the ones not reached yet left open", () => {
    const steps = ticketTimeline(
      ticket("T-5", 6 * MIN, "ACKNOWLEDGED", { acknowledgedAt: new Date(NOW).toISOString() }),
    );
    expect(steps.map((s) => s.label)).toEqual([
      "Order sent",
      "Ticket created",
      "Acknowledged",
      "Started cooking",
      "Ready",
      "Handed over",
    ]);
    expect(steps.map((s) => s.at !== null)).toEqual([true, true, true, false, false, false]);
  });

  test("formatGap rounds to minutes and calls anything shorter right away", () => {
    expect(formatGap(20_000)).toBe("Right away");
    expect(formatGap(4 * MIN + 10_000)).toBe("4 min later");
  });
});

describe("handed over", () => {
  const handed = (sentMsAgo: number, tookMs: number) =>
    ticket("T-9", sentMsAgo, "HANDED_OVER", { handedOverAt: new Date(NOW - sentMsAgo + tookMs).toISOString() });

  test("the clock stops at the handover and it's never flagged", () => {
    const slow = handed(60 * MIN, 22 * MIN);
    expect(formatElapsed(elapsedMs(slow, NOW))).toBe("22:00");
    expect(flagReason(slow, NOW)).toBeNull();
  });

  test("only shows when its stage is asked for, latest handover first", () => {
    const tickets = [ticket("T-1", MIN), handed(50 * MIN, 10 * MIN), handed(40 * MIN, 12 * MIN)];
    const none = { search: "", stage: undefined };
    expect(filterTickets(tickets, none, NOW).map((t) => t.number)).toEqual(["T-1"]);
    const done = filterTickets(tickets, { ...none, stage: "HANDED_OVER" }, NOW);
    expect(done.map((t) => t.handedOverAt)).toEqual([
      new Date(NOW - 28 * MIN).toISOString(),
      new Date(NOW - 40 * MIN).toISOString(),
    ]);
  });

  test("a past day lists every ticket, open ones before handed-over ones", () => {
    const tickets = [handed(50 * MIN, 10 * MIN), ticket("T-1", MIN), handed(40 * MIN, 12 * MIN)];
    const all = filterTickets(tickets, { search: "", stage: undefined, withHandedOver: true }, NOW);
    expect(all.map((t) => t.handedOverAt)).toEqual([
      null,
      new Date(NOW - 28 * MIN).toISOString(),
      new Date(NOW - 40 * MIN).toISOString(),
    ]);
  });
});

test("only handed-over delivery tickets show handoff photos", () => {
  expect(showsHandoffPhotos(ticket("T-1", MIN, "HANDED_OVER", { channel: "GRABFOOD" }))).toBe(true);
  expect(showsHandoffPhotos(ticket("T-1", MIN, "HANDED_OVER", { channel: "FOODPANDA" }))).toBe(true);
  expect(showsHandoffPhotos(ticket("T-1", MIN, "HANDED_OVER", { channel: "DINE_IN" }))).toBe(false);
  expect(showsHandoffPhotos(ticket("T-1", MIN, "HANDED_OVER", { channel: "TAKEAWAY" }))).toBe(false);
  expect(showsHandoffPhotos(ticket("T-1", MIN, "READY", { channel: "GRABFOOD" }))).toBe(false);
});

describe("QC history", () => {
  const withChecks = (...statuses: QcStatus[]) => statuses.map((status, i) => attempt(i + 1, status));

  test("only tickets that have been through QC have a history to show", () => {
    expect(hasQcHistory(ticket("T-1", MIN, "PREPARING"))).toBe(false);
    expect(hasQcHistory(ticket("T-1", MIN, "FOR_CHECKING"))).toBe(false);
    expect(hasQcHistory(ticket("T-1", MIN, "FOR_CHECKING", { qcFailureCount: 1 }))).toBe(true);
    expect(hasQcHistory(ticket("T-1", MIN, "CHECKING"))).toBe(true);
    expect(hasQcHistory(ticket("T-1", MIN, "HANDED_OVER"))).toBe(true);
  });

  test("sums the checks up in one line", () => {
    expect(qcSummary(withChecks())).toBe("Not checked yet");
    expect(qcSummary(withChecks(), 2)).toBe("Failed QC twice");
    expect(qcSummary(withChecks("IN_PROGRESS"))).toBe("Being checked");
    expect(qcSummary(withChecks("PASSED"))).toBe("Passed first time");
    expect(qcSummary(withChecks("FAILED", "PASSED"))).toBe("Passed on check 2 · failed once");
    expect(qcSummary(withChecks("FAILED", "FAILED"))).toBe("2 checks · failed twice");
    expect(qcSummary(withChecks("FAILED", "IN_PROGRESS"))).toBe("Being rechecked · failed once");
  });
});
