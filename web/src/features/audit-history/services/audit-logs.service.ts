import {
  auditLogSchema,
  auditLogsPageSchema,
  type AuditLog,
  type AuditLogsPage,
  type AuditOutcomeFilter,
} from "../schemas/auditLogSchema";

export type AuditLogFilters = {
  outcome: AuditOutcomeFilter;
  /** Exact action codes, e.g. USER_UPDATED; any of them matches. Empty means every action. */
  actions?: string[];
  /** Actor name or username. */
  search?: string;
  /** Asia/Manila YYYY-MM-DD, inclusive. */
  from?: string;
  to?: string;
};

export type GetAuditLogsParams = AuditLogFilters & { page: number; limit: number };

export async function getAuditLogs({
  page,
  limit,
  outcome,
  actions,
  search,
  from,
  to,
}: GetAuditLogsParams): Promise<AuditLogsPage> {
  const params = new URLSearchParams({ page: String(page), limit: String(limit) });
  if (outcome !== "all") params.set("outcome", outcome);
  if (actions?.length) params.set("action", actions.join(","));
  if (search) params.set("search", search);
  if (from) params.set("from", from);
  if (to) params.set("to", to);

  let response: Response;
  try {
    response = await fetch(`/api/audit-logs?${params}`, {
      headers: { Accept: "application/json" },
      cache: "no-store",
      signal: AbortSignal.timeout(10_000),
    });
  } catch {
    throw new Error("Unable to reach the server. Please try again.");
  }

  if (response.status === 401) throw new Error("Your session has expired. Please sign in again.");
  if (response.status === 403) throw new Error("You don't have permission to view the audit history.");
  if (!response.ok) throw new Error("Unable to load the audit history. Please try again.");

  const body: unknown = await response.json().catch(() => null);
  const result = auditLogsPageSchema.safeParse(body);
  if (!result.success) throw new Error("The server returned an invalid audit history.");

  return result.data;
}

/** One audit log entry by ID, for deep-linking ?entry=<uuid>. */
export async function getAuditLog(id: string): Promise<AuditLog> {
  let response: Response;
  try {
    response = await fetch(`/api/audit-logs/${encodeURIComponent(id)}`, {
      headers: { Accept: "application/json" },
      cache: "no-store",
      signal: AbortSignal.timeout(10_000),
    });
  } catch {
    throw new Error("Unable to reach the server. Please try again.");
  }

  if (response.status === 401) throw new Error("Your session has expired. Please sign in again.");
  if (response.status === 403) throw new Error("You don't have permission to view this audit entry.");
  if (response.status === 404) throw new Error("Audit entry not found.");
  if (!response.ok) throw new Error("Unable to load this audit entry. Please try again.");

  const body: unknown = await response.json().catch(() => null);
  const result = auditLogSchema.safeParse(body);
  if (!result.success) throw new Error("The server returned an invalid audit entry.");

  return result.data;
}
