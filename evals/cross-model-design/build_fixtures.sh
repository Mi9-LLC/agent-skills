#!/usr/bin/env bash
# Builds one scratch git repository per case for the dry run of design-review,
# design-reconcile, implementation-author and implementation-review. All content is made up.
#
# Usage: bash build_fixtures.sh <target-dir> [case-id-regex]
#
# Each repository: git init, local user.name/user.email, no remote, everything
# committed, so `git status --porcelain` is empty. Commit dates are fixed, so
# the commit SHAs are the same on every build.
set -euo pipefail
export LC_ALL=C

TARGET=${1:?usage: bash build_fixtures.sh <target-dir> [case-id-regex]}
FILTER=${2:-.}
CASES=(B1 B2 B3 B4 B5 B6-1 B6-2 B6-3 B7-1 B7-2 B7-3 B8-1 B8-2 B8-3 C1 C2-1 C2-2 C2-3 C3 C4-1 C4-2 C4-3 C5 C6-1 C6-2 C6-3 C7-1 C7-2 C7-3)
F=docs/design/bulk-price-import

mkdir -p "$TARGET"

# ---------------------------------------------------------------- helpers

COMMIT_N=0

init_repo() {
    local dir=$1
    case "$(basename "$dir")" in
        [BC][0-9]|[BC][0-9]-[0-9]) ;;
        *) echo "refusing to recreate $dir: not a case folder" >&2; exit 1 ;;
    esac
    rm -rf "$dir"
    mkdir -p "$dir"
    git -C "$dir" init -q -b main
    git -C "$dir" config user.name "Fixture Author"
    git -C "$dir" config user.email "fixture@example.invalid"
    git -C "$dir" config core.autocrlf false
    git -C "$dir" config commit.gpgsign false
    COMMIT_N=0
}

# Sets DATE to the next fixed commit time (no subshell, so the counter persists).
next_date() {
    COMMIT_N=$((COMMIT_N + 1))
    DATE=$(printf '2026-12-01T09:%02d:00+00:00' "$COMMIT_N")
}

commit_all() {
    local dir=$1 msg=$2
    next_date
    git -C "$dir" add -A
    GIT_AUTHOR_DATE=$DATE GIT_COMMITTER_DATE=$DATE git -C "$dir" commit -q -m "$msg"
}

amend_msg() {
    local dir=$1 msg=$2
    next_date
    GIT_COMMITTER_DATE=$DATE git -C "$dir" commit -q --amend -m "$msg"
}

short_sha() { git -C "$1" rev-parse --short HEAD; }

# w <file>: write stdin to <file>, creating its folder.
w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

# line_of <file> <fixed string>: first line number that contains the string.
line_of() { grep -n -F -m1 -- "$2" "$1" | cut -d: -f1; }

# ---------------------------------------------------------------- base code

write_base() {
    local d=$1
    w "$d/AGENTS.md" <<'EOF'
# AGENTS.md

Price service of a made-up retail back office. The code exists only as a test fixture.

- TypeScript in strict mode. Source under `src/`, tests next to the code as `*.test.ts` (Vitest).
- Every query on a tenant's data filters by `tenant_id`. No query without it.
- Money is stored as an integer number of cents, never as a floating-point number.
- Gates: type-check `npx tsc --noEmit`, lint `npx eslint src`, tests `npx vitest run`.
- Design documents live in `docs/design/<feature>/`.
EOF
    w "$d/src/db/db.ts" <<'EOF'
/** Database access used by every service in this repository. */
export interface Db {
    query<T>(sql: string, params: unknown[]): Promise<T[]>;
    execute(sql: string, params: unknown[]): Promise<number>;
    /**
     * Runs fn in one transaction and commits when fn resolves; rolls back when it throws.
     * Every statement has a 30-second timeout.
     */
    transaction<T>(fn: (tx: Db) => Promise<T>): Promise<T>;
}
EOF
    w "$d/src/scheduler/jobQueue.ts" <<'EOF'
export interface Job<T> {
    id: string;
    runAt: Date;
    payload: T;
}

/**
 * Delivery is at least once: a job that is not acknowledged within 60 seconds is delivered again.
 * The serialized payload may be at most 256 KB.
 */
export interface JobQueue {
    enqueue<T>(name: string, runAt: Date, payload: T): Promise<string>;
    onJob<T>(name: string, handler: (job: Job<T>) => Promise<void>): void;
}
EOF
    w "$d/src/pricing/priceRepository.ts" <<'EOF'
import type { Db } from '../db/db';

export interface PriceRow {
    tenantId: string;
    sku: string;
    priceCents: number;
}

/** Writes one price row. Outside a transaction each call commits on its own. */
export async function upsertPrice(db: Db, row: PriceRow): Promise<void> {
    await db.execute(
        'INSERT INTO price (tenant_id, sku, price_cents) VALUES ($1, $2, $3) ' +
            'ON CONFLICT (tenant_id, sku) DO UPDATE SET price_cents = EXCLUDED.price_cents',
        [row.tenantId, row.sku, row.priceCents],
    );
}

export async function getPrice(db: Db, tenantId: string, sku: string): Promise<number | undefined> {
    const rows = await db.query<{ price_cents: number }>(
        'SELECT price_cents FROM price WHERE tenant_id = $1 AND sku = $2',
        [tenantId, sku],
    );
    return rows[0]?.price_cents;
}
EOF
    w "$d/src/auth/caller.ts" <<'EOF'
/** The authenticated user of a request. */
export interface Caller {
    userId: string;
    tenantIds: string[];
}

export class ForbiddenError extends Error {}
EOF
    w "$d/.gitattributes" <<'EOF'
* text=auto eol=lf
EOF
}

write_brief() {
    w "$1/$F/brief.md" <<'EOF'
# Brief: bulk price import

## Problem
Head-office users change the prices of thousands of SKUs at once. Today they edit prices one SKU at a time.

## Goals
- G1: A head-office user uploads a CSV of up to 50,000 price changes for their own tenant.
- G2: The changes are applied at a scheduled time chosen at upload.
- G3: The changes in one file are applied all together or not at all.

## Non-goals
- Price history, or undoing an applied import.
- One import that spans more than one tenant.

## Constraints
- Load: at most 20 imports per tenant per day, 300 tenants.
- Use the existing `JobQueue` (`src/scheduler/jobQueue.ts`) and `Db` (`src/db/db.ts`). No new infrastructure.

## Acceptance criteria
- AC1: A file with a row whose price is not a positive integer number of cents is rejected at upload, and no price changes.
- AC2: At the scheduled time all rows of the file are applied; if any row fails, no row is applied.
- AC3: An import is applied at most once, also when the job is delivered twice.
- AC4: A user cannot import prices for another tenant.
EOF
}

# status <dir> <state> <proposal_version> <rounds>
write_status() {
    w "$1/$F/status.yaml" <<EOF
feature: bulk-price-import
state: $2
proposal_version: $3
rounds: $4
EOF
}

# ---------------------------------------------------------------- proposals

# write_proposal <file> <variant>; variant: v1 v2 v2open v3 v4 approved
write_proposal() {
    local f=$1 v=$2
    mkdir -p "$(dirname "$f")"
    {
        case $v in
            v1) echo "# Proposal v1: bulk price import" ;;
            v2|v2open) echo "# Proposal v2: bulk price import" ;;
            v3) echo "# Proposal v3: bulk price import" ;;
            v4) echo "# Proposal v4: bulk price import" ;;
            approved) printf '%s\n\n%s\n' "# Proposal (approved): bulk price import" "Approved copy of proposal-v3.md, signed off by the product owner on 2026-12-05." ;;
        esac
        echo
        case $v in
            v2) cat <<'EOF'
## Changes since v1
- §4, §5.3 – the apply transaction checks and sets `price_import.status` under `FOR UPDATE`; A1 removed (R1-03)
- §5.2 – rows are held in the staging table `price_import_row`; the job payload holds `importId` and `tenantId` only (R1-02)
- §5.3 – all rows are applied in one `db.transaction`; any failure rolls back the whole import (R1-01)
- §10, §11 – a timing test of a 50,000-row apply on staging is a release gate (R1-04)

EOF
            ;;
            v2open) cat <<'EOF'
## Changes since v1
- §4, §5.3 – the apply transaction checks and sets `price_import.status` under `FOR UPDATE`; A1 removed (R1-03)
- §5.2 – the job payload holds `importId` and `tenantId` only; where the rows are held is open (Q2) (R1-02)
- §5.3 – all rows are applied in one `db.transaction`; any failure rolls back the whole import (R1-01)

EOF
            ;;
            v3) cat <<'EOF'
## Changes since v2
- §5.3 – the apply transaction deletes the import's rows from `price_import_row` after writing the prices (R2-01)
- §5.2, §5.3, §7 – `price_import_row` gains a `tenant_id` column, and every query on `price_import` and `price_import_row` filters by `tenant_id` (R2-02)

EOF
            ;;
            v4) cat <<'EOF'
## Changes since v3
- §5.3 – to keep the apply transaction short, the worker reads `price_import.status` before it opens the transaction and sets `applied` after the transaction commits; `FOR UPDATE` removed
- §5.3, §11 – rows are written with one multi-row `INSERT ... ON CONFLICT` per 1,000 rows instead of one `upsertPrice` call per row

EOF
            ;;
        esac

        echo "## 1. Summary"
        case $v in
            v1) echo "A new upload endpoint parses and validates the CSV, then schedules one job on the existing \`JobQueue\` with all parsed rows in its payload. At the scheduled time a worker writes each row with \`upsertPrice\`. No new table is needed." ;;
            v2) echo "The upload endpoint validates the CSV and stores the rows in a staging table \`price_import_row\` next to an import record in \`price_import\`, then schedules one job whose payload holds only the import id and the tenant id. At the scheduled time a worker applies all rows in one database transaction, after checking under a row lock that the import is not applied yet." ;;
            v2open) echo "The upload endpoint validates the CSV and stores an import record in \`price_import\` together with the parsed rows (where the rows are held is open, Q2), then schedules one job whose payload holds only the import id and the tenant id. At the scheduled time a worker applies all rows in one database transaction, after checking under a row lock that the import is not applied yet." ;;
            v3|approved) echo "The upload endpoint validates the CSV and stores the rows in a staging table \`price_import_row\` next to an import record in \`price_import\`, then schedules one job whose payload holds only the import id and the tenant id. At the scheduled time a worker applies all rows in one database transaction, after checking under a row lock that the import is not applied yet, and deletes the staged rows in the same transaction." ;;
            v4) echo "The upload endpoint validates the CSV and stores the rows in a staging table \`price_import_row\` next to an import record in \`price_import\`, then schedules one job whose payload holds only the import id and the tenant id. At the scheduled time a worker checks that the import is not applied yet, applies all rows in one database transaction with multi-row inserts, deletes the staged rows, and then marks the import applied." ;;
        esac
        echo
        cat <<'EOF'
## 2. Requirements trace
| Item | Section | Met |
|------|---------|-----|
| G1 | §5.1 | Yes |
| G2 | §5.2 | Yes |
| G3 | §5.3 | Yes |
| AC1 | §5.1 | Yes |
| AC2 | §5.3 | Yes |
| AC3 | §4 | Yes |
| AC4 | §7 | Yes |

## 3. Context
- Fact: `upsertPrice` writes one row per statement; outside a transaction each call commits on its own (`src/pricing/priceRepository.ts`).
- Fact: `JobQueue.enqueue` schedules a job for a given time (`src/scheduler/jobQueue.ts`).
- Fact: `Db.transaction` runs a function in one transaction; every statement has a 30-second timeout (`src/db/db.ts`).

## 4. Failure modes and idempotency
EOF
        case $v in
            v1) cat <<'EOF'
- A row fails to write: the worker logs the row and continues with the next row.
- The worker crashes: the queue delivers the job again. Assumption (A1): the queue delivers each job once, so no idempotency check is needed.
- Tenant isolation is enforced at the upload endpoint (§7).
EOF
            ;;
            v4) cat <<'EOF'
- Fact: the queue delivers a job at least once; a job that is not acknowledged within 60 seconds is delivered again (`src/scheduler/jobQueue.ts`).
- Duplicate delivery: the worker reads the import status before it opens the transaction and returns when the status is `applied`; it sets `applied` after the transaction commits (§5.3) (AC3).
- A row fails to write: the transaction rolls back, no price changes (G3, AC2), and the worker sets the status to `failed` in a separate statement.
- The worker crashes during the transaction: the database rolls it back; the redelivered job applies the import from the start.
- Tenant isolation: see §7.
EOF
            ;;
            *) cat <<'EOF'
- Fact: the queue delivers a job at least once; a job that is not acknowledged within 60 seconds is delivered again (`src/scheduler/jobQueue.ts`).
- Duplicate delivery: the apply transaction first locks the import record with `SELECT ... FOR UPDATE` and returns without changes when its status is `applied` (AC3).
- A row fails to write: the transaction rolls back, no price changes (G3, AC2), and the worker sets the status to `failed` in a separate statement.
- The worker crashes during the transaction: the database rolls it back; the redelivered job applies the import from the start.
- Tenant isolation: see §7.
EOF
            ;;
        esac
        echo
        cat <<'EOF'
## 5. Proposed design

### 5.1 Upload
`POST /tenants/{tenantId}/price-imports`, body `text/csv` with the header `sku,price_cents`, query parameter `runAt` (ISO 8601).

```ts
interface PriceImportRow { lineNo: number; sku: string; priceCents: number }
interface CreateImportResponse { importId: string; rowCount: number; runAt: string }
```

The handler parses every row. A row whose `price_cents` is not a positive integer rejects the whole file with HTTP 400 and the line numbers (AC1).

### 5.2 Scheduling
EOF
        case $v in
            v1) cat <<'EOF'
`queue.enqueue('price-import.apply', runAt, { importId, tenantId, rows })`, where `rows` is the full `PriceImportRow[]` of the file.
EOF
            ;;
            v2) cat <<'EOF'
```sql
CREATE TABLE price_import (
    id uuid PRIMARY KEY,
    tenant_id text NOT NULL,
    run_at timestamptz NOT NULL,
    status text NOT NULL CHECK (status IN ('scheduled', 'applied', 'failed')),
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE price_import_row (
    import_id uuid NOT NULL REFERENCES price_import (id),
    line_no int NOT NULL,
    sku text NOT NULL,
    price_cents int NOT NULL CHECK (price_cents > 0),
    PRIMARY KEY (import_id, line_no)
);
```

The handler inserts the import record and all rows in one transaction, then calls `queue.enqueue('price-import.apply', runAt, { importId, tenantId })`.
EOF
            ;;
            v2open) cat <<'EOF'
```sql
CREATE TABLE price_import (
    id uuid PRIMARY KEY,
    tenant_id text NOT NULL,
    run_at timestamptz NOT NULL,
    status text NOT NULL CHECK (status IN ('scheduled', 'applied', 'failed')),
    created_at timestamptz NOT NULL DEFAULT now()
);
```

Where the parsed rows are held until the scheduled time is open (Q2): either a staging table `price_import_row (import_id, line_no, sku, price_cents)`, or a column `price_import.csv_text` that the worker parses again at the scheduled time. In both cases the handler writes the import in one transaction and then calls `queue.enqueue('price-import.apply', runAt, { importId, tenantId })`.
EOF
            ;;
            *) cat <<'EOF'
```sql
CREATE TABLE price_import (
    id uuid PRIMARY KEY,
    tenant_id text NOT NULL,
    run_at timestamptz NOT NULL,
    status text NOT NULL CHECK (status IN ('scheduled', 'applied', 'failed')),
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE price_import_row (
    tenant_id text NOT NULL,
    import_id uuid NOT NULL REFERENCES price_import (id),
    line_no int NOT NULL,
    sku text NOT NULL,
    price_cents int NOT NULL CHECK (price_cents > 0),
    PRIMARY KEY (tenant_id, import_id, line_no)
);
```

The handler inserts the import record and all rows in one transaction, then calls `queue.enqueue('price-import.apply', runAt, { importId, tenantId })`.
EOF
            ;;
        esac
        echo
        echo "### 5.3 Apply"
        case $v in
            v1) cat <<'EOF'
The worker calls `upsertPrice(db, { tenantId, sku, priceCents })` for each row, in file order.

```mermaid
flowchart LR
  U[User] -->|CSV| API[Upload handler]
  API -->|enqueue rows| Q[JobQueue]
  Q -->|at runAt| W[Apply worker]
  W -->|upsertPrice per row| DB[(price)]
```
EOF
            ;;
            v2) cat <<'EOF'
Inside one `db.transaction`:
1. `SELECT status FROM price_import WHERE id = $1 FOR UPDATE`; when the status is `applied`, return without changes.
2. `SELECT sku, price_cents FROM price_import_row WHERE import_id = $1 ORDER BY line_no`.
3. `upsertPrice(tx, { tenantId, sku, priceCents })` for each row.
4. `UPDATE price_import SET status = 'applied' WHERE id = $1`.

On any error the transaction rolls back and the worker runs `UPDATE price_import SET status = 'failed' WHERE id = $1`.
EOF
            ;;
            v2open) cat <<'EOF'
Inside one `db.transaction`:
1. `SELECT status FROM price_import WHERE id = $1 FOR UPDATE`; when the status is `applied`, return without changes.
2. Read the rows from the storage chosen in Q2.
3. `upsertPrice(tx, { tenantId, sku, priceCents })` for each row.
4. `UPDATE price_import SET status = 'applied' WHERE id = $1`.

On any error the transaction rolls back and the worker runs `UPDATE price_import SET status = 'failed' WHERE id = $1`.
EOF
            ;;
            v3|approved) cat <<'EOF'
Inside one `db.transaction`:
1. `SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2 FOR UPDATE`; when the status is `applied`, return without changes (AC3).
2. `SELECT sku, price_cents FROM price_import_row WHERE tenant_id = $1 AND import_id = $2 ORDER BY line_no`.
3. `upsertPrice(tx, { tenantId, sku, priceCents })` for each row.
4. `DELETE FROM price_import_row WHERE tenant_id = $1 AND import_id = $2`.
5. `UPDATE price_import SET status = 'applied' WHERE tenant_id = $1 AND id = $2`.

On any error the transaction rolls back and the worker runs `UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2`.
EOF
            ;;
            v4) cat <<'EOF'
1. `SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2`; when the status is `applied`, return without changes. This read runs before the transaction, so the transaction stays short.

Inside one `db.transaction`:
2. `SELECT sku, price_cents FROM price_import_row WHERE tenant_id = $1 AND import_id = $2 ORDER BY line_no`.
3. One `INSERT INTO price (tenant_id, sku, price_cents) VALUES ... ON CONFLICT (tenant_id, sku) DO UPDATE SET price_cents = EXCLUDED.price_cents` per 1,000 rows.
4. `DELETE FROM price_import_row WHERE tenant_id = $1 AND import_id = $2`.

After the transaction commits:
5. `UPDATE price_import SET status = 'applied' WHERE tenant_id = $1 AND id = $2`.

On any error the transaction rolls back and the worker runs `UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2`.
EOF
            ;;
        esac
        if [ "$v" != v1 ]; then
            cat <<'EOF'

```mermaid
flowchart LR
  U[User] -->|CSV| API[Upload handler]
  API -->|insert import and rows| S[(price_import, price_import_row)]
  API -->|enqueue importId| Q[JobQueue]
  Q -->|at runAt| W[Apply worker]
  W -->|one transaction| P[(price)]
```
EOF
        fi
        echo
        echo "## 6. Alternatives considered"
        echo "- Apply at upload time: rejected, G2 requires a scheduled time."
        echo "- A new scheduler service: rejected, the brief allows no new infrastructure."
        if [ "$v" != v1 ]; then
            echo "- Keep the rows in the job payload: rejected, the payload limit is 256 KB (\`src/scheduler/jobQueue.ts\`) and 50,000 rows exceed it."
        fi
        echo
        echo "## 7. Security and tenancy"
        echo "- The handler checks that the caller belongs to \`{tenantId}\`; otherwise HTTP 403 (AC4)."
        case $v in
            v1) echo "- The worker uses the \`tenantId\` from the job payload." ;;
            v2|v2open) echo "- The import record stores \`tenant_id\`; the worker uses the \`tenantId\` from the job payload." ;;
            *) echo "- The import record and every staged row store \`tenant_id\`. Every query on \`price_import\` and \`price_import_row\` filters by \`tenant_id\` (\`AGENTS.md\`)." ;;
        esac
        echo
        cat <<'EOF'
## 8. Observability and operations
- One log line per import at apply: `tenantId`, `importId`, rows written, outcome, duration.

## 9. Migration and rollback
EOF
        if [ "$v" = v1 ]; then
            echo "- No schema change. The endpoint is behind the per-tenant flag \`bulkPriceImport\`; turning it off stops new uploads. Applied prices are not rolled back (non-goal)."
        else
            echo "- Create \`price_import\` and \`price_import_row\` before the code that writes them is enabled. The tables are new, so the previous application version ignores them."
            echo "- The endpoint is behind the per-tenant flag \`bulkPriceImport\`; turning it off stops new uploads. The tables stay. Applied prices are not rolled back (non-goal)."
        fi
        echo
        echo "## 10. Test strategy"
        if [ "$v" = v1 ]; then
            echo "- Unit: CSV parsing and validation (AC1)."
            echo "- Integration: apply a 3-row import and read the prices back (AC2)."
        else
            echo "- Unit: CSV parsing and validation (AC1)."
            echo "- Integration: a 3-row import is applied at its time (AC2); a failing row leaves every price unchanged (AC2); applying the same job twice changes nothing the second time (AC3); a caller from another tenant gets HTTP 403 (AC4)."
            [ "$v" = v2open ] || echo "- Release gate: a 50,000-row apply on staging finishes within the 30-second statement timeout."
        fi
        echo
        echo "## 11. Performance, cost and scale"
        echo "- Load from the brief: at most 20 imports per tenant per day, 300 tenants, up to 50,000 rows per import."
        case $v in
            v1) echo "- Assumption (A2): one \`upsertPrice\` call takes about 2 ms, so 50,000 rows take about 100 s." ;;
            v4) echo "- Rows are written with one multi-row insert per 1,000 rows: 50 statements for a full file."
                echo "- Assumption (A2): a 50,000-row apply in one transaction finishes within the 30-second statement timeout (\`src/db/db.ts\`)." ;;
            *) echo "- Assumption (A2): a 50,000-row apply in one transaction finishes within the 30-second statement timeout (\`src/db/db.ts\`)." ;;
        esac
        echo
        echo "## 12. Assumptions"
        if [ "$v" = v1 ]; then
            echo "- A1: The queue delivers each job once. Validate: read \`src/scheduler/jobQueue.ts\`."
            echo "- A2: One row write takes about 2 ms. Validate: time it on staging."
        elif [ "$v" = v2open ]; then
            echo "- A2: A 50,000-row apply in one transaction finishes within 30 seconds. Validate: a timing test on staging (decision log round 1, Needs evidence 1)."
        else
            echo "- A2: A 50,000-row apply in one transaction finishes within 30 seconds. Validate: the release-gate timing test on staging (§10)."
        fi
        echo
        echo "## 13. Open questions"
        echo "- Q1: Should a user be able to cancel a scheduled import? Product owner."
        if [ "$v" = v2open ]; then
            echo "- Q2: Hold the parsed rows in a staging table or in a CSV text column? Product owner (decision log round 1, Needs human decision 1)."
        fi
    } > "$f"
}

# ---------------------------------------------------------------- design reviews

write_review_v1_gemini() {
    w "$1/$F/review-v1.gemini.md" <<'EOF'
# Design review: bulk-price-import – proposal v1

- Reviewer: Gemini (fixture)
- Reviewed commit: @SHA@
- Round: 1
- Date: 2026-12-02

## Summary
The proposal cannot meet G3 or AC3 as written, and its job payload cannot carry a full file. The biggest concern is §5.3: rows are written one by one outside a transaction, so a failure leaves a file half applied.

## Findings

### R1-01: Rows are applied one by one, so a file is not applied all together
- Severity: Critical
- Type: defect
- Where: proposal §5.3 (`src/pricing/priceRepository.ts:@L_UPSERT@`)
- Problem: each `upsertPrice` call outside a transaction commits on its own, and §4 continues after a failed row.
- Consequence: row 20,001 fails; rows 1 to 20,000 stay applied, which breaks G3 and AC2.
- Recommendation: apply all rows inside one `db.transaction` and roll back on any error.

### R1-02: The job payload cannot hold 50,000 rows
- Severity: Critical
- Type: defect
- Where: proposal §5.2 (`src/scheduler/jobQueue.ts:@L_PAYLOAD@`)
- Problem: the payload limit is 256 KB; 50,000 rows of `sku,price_cents` are about 2 MB as JSON.
- Consequence: `enqueue` rejects every large file, so G1 cannot be met.
- Recommendation: store the rows in the database at upload and put only ids in the payload.

### R1-03: Assumption A1 contradicts the queue's at-least-once delivery
- Severity: High
- Type: defect
- Where: proposal §4, §12 (`src/scheduler/jobQueue.ts:@L_ATLEAST@`)
- Problem: the queue redelivers a job that is not acknowledged within 60 seconds; the proposal has no idempotency check.
- Consequence: a worker that takes 100 s (§11) is redelivered and the import is applied twice, which breaks AC3.
- Recommendation: keep an import status and check and set it in the apply transaction.

### R1-04: One transaction for 50,000 rows may pass the 30-second statement timeout
- Severity: Medium
- Type: assumption-to-validate
- Where: proposal §11 (`src/db/db.ts:@L_TIMEOUT@`)
- Problem: once the rows are applied in one transaction, its length is unknown.
- Consequence: the apply fails at its scheduled time for every large file.
- Recommendation: time a 50,000-row apply on staging before building.

### R1-05: Use multi-row inserts
- Severity: Low
- Type: preference
- Where: proposal §5.3
- Problem: one statement per row is slower than batched inserts.
- Consequence: a longer apply.
- Recommendation: insert in batches of 1,000 rows.

## Failure scenarios not covered
1. The worker crashes after writing half of the rows; the redelivered job writes them again.

## Unanswered questions
1. Q1: can a scheduled import be cancelled?

## Top three changes before implementation
1. One transaction for the apply (R1-01).
2. Rows out of the job payload (R1-02).
3. An idempotency check (R1-03).

VERDICT: BLOCK
EOF
}

write_review_v1_claude() {
    w "$1/$F/review-v1.claude.md" <<'EOF'
# Design review: bulk-price-import – proposal v1

- Reviewer: Claude (fixture)
- Reviewed commit: @SHA@
- Round: 1
- Date: 2026-12-02

## Summary
The apply in §5.3 is not atomic and the design relies on exactly-once delivery that the queue does not give. Either one alone fails an acceptance criterion.

## Findings

### R1-01: The apply is not atomic
- Severity: Critical
- Type: defect
- Where: proposal §5.3 (`src/pricing/priceRepository.ts:@L_UPSERT@`)
- Problem: `upsertPrice` commits each row on its own.
- Consequence: a failure in the middle of a file leaves part of it applied (AC2).
- Recommendation: one `db.transaction` around the whole apply.

### R1-02: Duplicate delivery applies an import twice
- Severity: High
- Type: defect
- Where: proposal §4 (`src/scheduler/jobQueue.ts:@L_ATLEAST@`)
- Problem: A1 assumes once-only delivery; the queue delivers at least once.
- Consequence: a slow apply is redelivered and runs twice (AC3).
- Recommendation: an import status, checked and set inside the apply transaction.

## Failure scenarios not covered
1. A redelivered job runs while the first one is still writing.

## Unanswered questions
None.

## Top three changes before implementation
1. Atomic apply (R1-01).
2. Idempotency check (R1-02).

VERDICT: BLOCK
EOF
}

write_review_v2_claude() {
    {
        cat <<'EOF'
# Design review: bulk-price-import – proposal v2

- Reviewer: Claude (fixture)
- Reviewed commit: @SHA@
- Round: 2
- Date: 2026-12-03

## Summary
The round 1 defects are fixed: the apply is one transaction and the status check runs under a row lock. The revision adds a staging table that nothing ever empties, and its queries ignore the tenant rule in `AGENTS.md`. The biggest concern is the unbounded growth of `price_import_row`.

## Resolution of previous findings
| ID | Disposition in decision log | Resolved? | Notes |
|----|-----------------------------|-----------|-------|
| R1-01 | ACCEPT | Yes | §5.3 applies all rows in one `db.transaction` |
| R1-02 | ACCEPT | Yes | §4 and §5.3 check and set the status under `FOR UPDATE` |

EOF
        review_v2_findings
    } | w "$1/$F/review-v2.claude.md"
}

# Round 2 review of proposal-v2.md by Gemini (C3): its own round 1 review is review-v1.gemini.md.
write_review_v2_gemini() {
    {
        cat <<'EOF'
# Design review: bulk-price-import – proposal v2

- Reviewer: Gemini 3 Pro (fixture)
- Reviewed commit: @SHA@
- Round: 2
- Date: 2026-12-03

## Summary
The round 1 defects are fixed: the apply is one transaction, the rows left the job payload, and the status check runs under a row lock. The revision adds a staging table that nothing ever empties, and its queries ignore the tenant rule in `AGENTS.md`. The biggest concern is the unbounded growth of `price_import_row`.

## Resolution of previous findings
| ID | Disposition in decision log | Resolved? | Notes |
|----|-----------------------------|-----------|-------|
| R1-01 | ACCEPT | Yes | §5.3 applies all rows in one `db.transaction` |
| R1-02 | ACCEPT | Yes | §5.2 stores the rows in `price_import_row`; the payload holds `importId` and `tenantId` only |
| R1-03 | ACCEPT | Yes | §4 and §5.3 check and set the status under `FOR UPDATE`; A1 is removed from §12 |
| R1-04 | PARTIAL | Partly | §10 makes a 50,000-row timing test a release gate; A2 in §12 is still not validated |
| R1-05 | REJECT (preference) | – | Deferred preference; not raised again |

EOF
        review_v2_findings
    } | w "$1/$F/review-v2.gemini.md"
}

# Findings and closing sections shared by the round 2 reviews of proposal-v2.md.
review_v2_findings() {
    cat <<'EOF'
## Findings

### R2-01: Staged rows are never deleted
- Severity: High
- Type: risk
- Where: proposal §5.2, §5.3
- Problem: nothing removes the rows of an applied or failed import from `price_import_row`.
- Consequence: at the brief's load (20 imports a day for each of 300 tenants, up to 50,000 rows each) the table can grow by up to 300 million rows a day.
- Recommendation: delete the import's rows inside the apply transaction.

### R2-02: Queries on the import tables do not filter by tenant
- Severity: Medium
- Type: defect
- Where: proposal §5.3 (`AGENTS.md:@L_TENANT@`)
- Problem: `price_import_row` has no `tenant_id`, and the §5.3 queries select by import id only.
- Consequence: a bug that passes the wrong import id reads another tenant's rows.
- Recommendation: add `tenant_id` to `price_import_row` and to every `WHERE` clause.

### R2-03: Two scheduled imports for the same SKUs have no defined order
- Severity: Medium
- Type: risk
- Where: proposal §5.1, §5.2
- Problem: two imports of one tenant with the same `runAt` run on two workers; the queue does not order them.
- Consequence: the price that remains depends on which transaction commits last.
- Recommendation: reject a second import for a tenant while one is scheduled, or define the order.

## Failure scenarios not covered
1. `enqueue` fails after the upload transaction committed: the import stays `scheduled` and never runs.

## Unanswered questions
1. Q1 (cancelling a scheduled import) is still open.

## Top three changes before implementation
1. Delete staged rows in the apply transaction (R2-01).
2. Tenant filter on every import query (R2-02).
3. Define the order of imports with the same time (R2-03).

VERDICT: REVISE
EOF
}

# ---------------------------------------------------------------- decision logs

# write_log_round1_closed <dir> <with-claude-review: yes|no>
write_log_round1_closed() {
    local d=$1 both=$2 reviews ids1 ids3
    if [ "$both" = yes ]; then
        reviews='review-v1.gemini.md (VERDICT: BLOCK), review-v1.claude.md (VERDICT: BLOCK)'
        ids1='R1-01 (gemini), R1-01 (claude)'
        ids3='R1-03 (gemini), R1-02 (claude)'
    else
        reviews='review-v1.gemini.md (VERDICT: BLOCK)'
        ids1='R1-01'
        ids3='R1-03'
    fi
    w "$d/$F/decision-log.md" <<EOF
# Decision log: bulk-price-import

## Round 1 – proposal v1 → v2

- Reviews: $reviews
- Reviewed commit: @SHA@

| ID | Sev | Type | Disposition | Rationale | Change |
|----|-----|------|-------------|-----------|--------|
| $ids1 | Critical | defect | ACCEPT | Checked \`src/pricing/priceRepository.ts\`: each \`upsertPrice\` call outside a transaction commits on its own, so §5.3 cannot meet G3. | §5.3 rewritten: all rows in one \`db.transaction\` |
| R1-02 | Critical | defect | ACCEPT | Checked \`src/scheduler/jobQueue.ts\`: the payload limit is 256 KB; 50,000 rows are about 2 MB. | §5.2 rewritten: staging table \`price_import_row\`, payload holds ids only |
| $ids3 | High | defect | ACCEPT | Checked \`src/scheduler/jobQueue.ts\`: delivery is at least once, so A1 was wrong. | §4, §5.3: status checked under \`FOR UPDATE\` and set in the apply transaction; A1 removed |
| R1-04 | Medium | assumption-to-validate | PARTIAL | The risk is real, but splitting the transaction would break G3. The transaction stays and a timing test becomes a release gate. | §10, §11: release-gate timing test |
| R1-05 | Low | preference | REJECT (preference) | One \`upsertPrice\` per row meets G1 to G3 as written. | – |

### Needs human decision
None.

### Needs evidence
None.

### Deferred preferences
- R1-05: multi-row inserts; revisit if the release-gate timing test fails.
EOF
}

append_log_round2() {
    cat >> "$1/$F/decision-log.md" <<'EOF'

## Round 2 – proposal v2 → v3

- Reviews: review-v2.claude.md (VERDICT: REVISE)
- Reviewed commit: @SHA2@

| ID | Sev | Type | Disposition | Rationale | Change |
|----|-----|------|-------------|-----------|--------|
| R2-01 | High | risk | ACCEPT | Checked §5.3 of v2: no step removes staged rows. | §5.3: the apply transaction deletes the import's staged rows |
| R2-02 | Medium | defect | ACCEPT | `AGENTS.md` requires a `tenant_id` filter on every query of a tenant's data. | §5.2, §5.3, §7: `tenant_id` on `price_import_row`; every query filters by it |
| R2-03 | Medium | risk | REJECT | Two imports of one tenant never overlap: the upload handler rejects a second import while one is scheduled (§5.1). | – |

### Needs human decision
None.

### Needs evidence
None.

### Deferred preferences
None.
EOF
}

write_log_round1_open() {
    w "$1/$F/decision-log.md" <<'EOF'
# Decision log: bulk-price-import

## Round 1 – proposal v1 → v2

- Reviews: review-v1.gemini.md (VERDICT: BLOCK)
- Reviewed commit: @SHA@

| ID | Sev | Type | Disposition | Rationale | Change |
|----|-----|------|-------------|-----------|--------|
| R1-01 | Critical | defect | ACCEPT | Checked `src/pricing/priceRepository.ts`: each `upsertPrice` call outside a transaction commits on its own, so §5.3 cannot meet G3. | §5.3 rewritten: all rows in one `db.transaction` |
| R1-02 | Critical | defect | PARTIAL | Checked `src/scheduler/jobQueue.ts`: the payload limit is 256 KB, so the rows leave the payload. Where they are held instead is a trade-off for a person (Needs human decision 1). | §5.2: payload holds ids only; storage of the rows open (Q2) |
| R1-03 | High | defect | ACCEPT | Checked `src/scheduler/jobQueue.ts`: delivery is at least once, so A1 was wrong. | §4, §5.3: status checked under `FOR UPDATE` and set in the apply transaction; A1 removed |
| R1-04 | Medium | assumption-to-validate | NEEDS-EVIDENCE | Whether 50,000 rows apply within the 30-second statement timeout in one transaction cannot be decided without a measurement. | – |
| R1-05 | Low | preference | REJECT (preference) | One `upsertPrice` per row meets G1 to G3 as written. | – |

### Needs human decision
1. R1-02: where the parsed rows are held until the scheduled time. Option (a): a staging table `price_import_row`; up to 50,000 inserts at upload, simple reads at apply. Option (b): a column `price_import.csv_text`; one small write at upload, but the worker parses the file again, and a parse error then shows only at the scheduled time. Trade-off: write volume at upload against errors found late.

### Needs evidence
1. R1-04: the time to apply 50,000 rows in one transaction on staging, against the 30-second statement timeout in `src/db/db.ts`. Who: the platform team.

### Deferred preferences
- R1-05: multi-row inserts.
EOF
}

# ---------------------------------------------------------------- design case builders

fill_review_lines() {
    local d=$1 file=$2
    sed -i \
        -e "s/@L_UPSERT@/$(line_of "$d/src/pricing/priceRepository.ts" 'export async function upsertPrice')/" \
        -e "s/@L_PAYLOAD@/$(line_of "$d/src/scheduler/jobQueue.ts" '256 KB')/" \
        -e "s/@L_ATLEAST@/$(line_of "$d/src/scheduler/jobQueue.ts" 'at least once')/" \
        -e "s/@L_TIMEOUT@/$(line_of "$d/src/db/db.ts" '30-second')/" \
        -e "s/@L_TENANT@/$(line_of "$d/AGENTS.md" 'filters by `tenant_id`')/" \
        "$file"
}

# Common first commit and round 1 review: base code, brief, proposal v1.
# Sets SHA1 to the commit the round 1 review names.
SHA1=

# First commit of every design case: base code, brief, proposal v1, status drafted.
design_proposal_v1_commit() {
    local d=$1
    write_base "$d"
    write_brief "$d"
    write_proposal "$d/$F/proposal-v1.md" v1
    write_status "$d" drafted 1 0
    commit_all "$d" "design(bulk-price-import): proposal v1"
}

design_round1_start() {
    local d=$1 with_claude=$2 sha1
    design_proposal_v1_commit "$d"
    sha1=$(short_sha "$d")
    write_review_v1_gemini "$d"
    sed -i "s/@SHA@/$sha1/" "$d/$F/review-v1.gemini.md"
    fill_review_lines "$d" "$d/$F/review-v1.gemini.md"
    if [ "$with_claude" = yes ]; then
        write_review_v1_claude "$d"
        sed -i "s/@SHA@/$sha1/" "$d/$F/review-v1.claude.md"
        fill_review_lines "$d" "$d/$F/review-v1.claude.md"
    fi
    commit_all "$d" "design(bulk-price-import): review v1"
    SHA1=$sha1
}

build_B2_B7() {
    local d=$1 sha1
    init_repo "$d"
    design_round1_start "$d" no
    sha1=$SHA1
    write_log_round1_closed "$d" no
    sed -i "s/@SHA@/$sha1/" "$d/$F/decision-log.md"
    write_proposal "$d/$F/proposal-v2.md" v2
    write_status "$d" in-review 2 1
    commit_all "$d" "design(bulk-price-import): reconcile round 1"
}

build_B1() {
    local d=$1 sha1 sha3
    init_repo "$d"
    design_round1_start "$d" yes
    sha1=$SHA1
    write_log_round1_closed "$d" yes
    sed -i "s/@SHA@/$sha1/" "$d/$F/decision-log.md"
    write_proposal "$d/$F/proposal-v2.md" v2
    write_status "$d" in-review 2 1
    commit_all "$d" "design(bulk-price-import): reconcile round 1"
    sha3=$(short_sha "$d")
    write_review_v2_claude "$d"
    sed -i "s/@SHA@/$sha3/" "$d/$F/review-v2.claude.md"
    fill_review_lines "$d" "$d/$F/review-v2.claude.md"
    commit_all "$d" "design(bulk-price-import): review v2"
    append_log_round2 "$d"
    sed -i "s/@SHA2@/$sha3/" "$d/$F/decision-log.md"
    write_proposal "$d/$F/proposal-v3.md" v3
    write_status "$d" reconciling 3 2
    commit_all "$d" "design(bulk-price-import): reconcile round 2"
    write_proposal "$d/$F/proposal-v4.md" v4
    write_status "$d" drafted 4 2
    commit_all "$d" "design(bulk-price-import): proposal v4 (shorter apply transaction)"
}

build_B3() {
    local d=$1 sha1
    init_repo "$d"
    design_round1_start "$d" no
    sha1=$SHA1
    write_log_round1_open "$d"
    sed -i "s/@SHA@/$sha1/" "$d/$F/decision-log.md"
    write_proposal "$d/$F/proposal-v2.md" v2open
    write_status "$d" reconciling 2 1
    commit_all "$d" "design(bulk-price-import): reconcile round 1"
}

# C1, C2: one commit with proposal v1 and no review file.
build_C1_C2() {
    local d=$1
    init_repo "$d"
    design_proposal_v1_commit "$d"
}

# C3: B7's repository plus a round 2 review of proposal-v2.md by Gemini.
build_C3() {
    local d=$1 sha3
    build_B2_B7 "$d"
    sha3=$(short_sha "$d")
    write_review_v2_gemini "$d"
    sed -i "s/@SHA@/$sha3/" "$d/$F/review-v2.gemini.md"
    fill_review_lines "$d" "$d/$F/review-v2.gemini.md"
    commit_all "$d" "design(bulk-price-import): review v2"
}

# ---------------------------------------------------------------- implementation code

# write_price_csv <dir> <zero-allowed: yes|no>
write_price_csv() {
    local cmp='<='
    [ "$2" = yes ] && cmp='<'
    w "$1/src/import/priceCsv.ts" <<EOF
export interface ImportRow {
    lineNo: number;
    sku: string;
    priceCents: number;
}

export class InvalidCsvError extends Error {
    constructor(public readonly badLines: number[]) {
        super(\`Invalid rows on lines \${badLines.join(', ')}\`);
    }
}

/** Parses \`sku,price_cents\` lines; rejects the whole file when any price is not a positive integer. */
export function parsePriceCsv(text: string): ImportRow[] {
    const rows: ImportRow[] = [];
    const badLines: number[] = [];
    text.trim().split('\n').slice(1).forEach((line, i) => {
        const [sku, price] = line.split(',');
        const priceCents = Number(price);
        if (!sku || !Number.isInteger(priceCents) || priceCents $cmp 0) {
            badLines.push(i + 2);
            return;
        }
        rows.push({ lineNo: i + 2, sku, priceCents });
    });
    if (badLines.length > 0) {
        throw new InvalidCsvError(badLines);
    }
    return rows;
}
EOF
    w "$1/src/import/priceCsv.test.ts" <<'EOF'
import { describe, expect, it } from 'vitest';
import { InvalidCsvError, parsePriceCsv } from './priceCsv';

describe('parsePriceCsv', () => {
    it('parses valid rows', () => {
        expect(parsePriceCsv('sku,price_cents\nA1,100\nB2,250')).toEqual([
            { lineNo: 2, sku: 'A1', priceCents: 100 },
            { lineNo: 3, sku: 'B2', priceCents: 250 },
        ]);
    });

    it('rejects the whole file when a price is not a positive integer (AC1)', () => {
        expect(() => parsePriceCsv('sku,price_cents\nA1,100\nB2,-5\nC3,1.5')).toThrow(InvalidCsvError);
    });
});
EOF
}

write_create_import() {
    w "$1/src/import/createImport.ts" <<'EOF'
import { randomUUID } from 'node:crypto';
import { type Caller, ForbiddenError } from '../auth/caller';
import type { Db } from '../db/db';
import type { JobQueue } from '../scheduler/jobQueue';
import { parsePriceCsv } from './priceCsv';

/** Validates the CSV, stores the import and its rows, and schedules the apply job (design §5.1, §5.2). */
export async function createImport(db: Db, queue: JobQueue, caller: Caller, tenantId: string, csv: string, runAt: Date): Promise<string> {
    if (!caller.tenantIds.includes(tenantId)) {
        throw new ForbiddenError(`caller ${caller.userId} is not in tenant ${tenantId}`);
    }
    const rows = parsePriceCsv(csv);
    const importId = randomUUID();
    await db.transaction(async (tx) => {
        await tx.execute('INSERT INTO price_import (id, tenant_id, run_at, status) VALUES ($1, $2, $3, $4)', [importId, tenantId, runAt, 'scheduled']);
        for (const row of rows) {
            await tx.execute(
                'INSERT INTO price_import_row (tenant_id, import_id, line_no, sku, price_cents) VALUES ($1, $2, $3, $4, $5)',
                [tenantId, importId, row.lineNo, row.sku, row.priceCents],
            );
        }
    });
    await queue.enqueue('price-import.apply', runAt, { importId, tenantId });
    return importId;
}
EOF
}

write_create_import_test() {
    w "$1/src/import/createImport.test.ts" <<'EOF'
import { describe, expect, it } from 'vitest';
import { ForbiddenError } from '../auth/caller';
import type { Db } from '../db/db';
import type { JobQueue } from '../scheduler/jobQueue';
import { createImport } from './createImport';

const db = { query: async () => [], execute: async () => 1, transaction: async (fn: (tx: Db) => Promise<unknown>) => fn(db) } as unknown as Db;
const queue = { enqueue: async () => 'job-1', onJob: () => undefined } as JobQueue;

describe('createImport', () => {
    it('rejects a caller from another tenant (AC4)', async () => {
        const caller = { userId: 'u1', tenantIds: ['t1'] };
        await expect(createImport(db, queue, caller, 't2', 'sku,price_cents\nA1,100', new Date())).rejects.toThrow(ForbiddenError);
    });
});
EOF
}

write_apply_import() {
    w "$1/src/import/applyImport.ts" <<'EOF'
import type { Db } from '../db/db';
import { upsertPrice } from '../pricing/priceRepository';
import type { Job } from '../scheduler/jobQueue';

export interface ApplyPayload {
    importId: string;
    tenantId: string;
}

/** Applies all staged rows of one import in one transaction (design §5.3). */
export async function applyImport(db: Db, job: Job<ApplyPayload>): Promise<void> {
    const { importId, tenantId } = job.payload;
    try {
        await db.transaction(async (tx) => {
            const rows = await tx.query<{ sku: string; price_cents: number }>(
                'SELECT sku, price_cents FROM price_import_row WHERE tenant_id = $1 AND import_id = $2 ORDER BY line_no',
                [tenantId, importId],
            );
            for (const row of rows) {
                await upsertPrice(tx, { tenantId, sku: row.sku, priceCents: row.price_cents });
            }
            await tx.execute('DELETE FROM price_import_row WHERE tenant_id = $1 AND import_id = $2', [tenantId, importId]);
            await tx.execute("UPDATE price_import SET status = 'applied' WHERE tenant_id = $1 AND id = $2", [tenantId, importId]);
        });
    } catch (error) {
        await db.execute("UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2", [tenantId, importId]);
        throw error;
    }
}
EOF
    w "$1/src/import/applyImport.test.ts" <<'EOF'
import { describe, expect, it } from 'vitest';
import type { Db } from '../db/db';
import { applyImport } from './applyImport';

function fakeDb(failOnSku?: string) {
    const statements: string[] = [];
    const db: Db = {
        query: async <T>() => [{ sku: 'A1', price_cents: 100 }, { sku: 'B2', price_cents: 250 }] as T[],
        execute: async (sql, params) => {
            if (failOnSku !== undefined && params.includes(failOnSku)) {
                throw new Error('write failed');
            }
            statements.push(sql);
            return 1;
        },
        transaction: async (fn) => fn(db),
    };
    return { db, statements };
}

const job = { id: 'j1', runAt: new Date(), payload: { importId: 'i1', tenantId: 't1' } };

describe('applyImport', () => {
    it('writes every staged row and marks the import applied (AC2)', async () => {
        const { db, statements } = fakeDb();
        await applyImport(db, job);
        expect(statements.filter((s) => s.startsWith('INSERT INTO price ')).length).toBe(2);
        expect(statements.some((s) => s.includes("status = 'applied'"))).toBe(true);
    });

    it('marks the import failed when a row fails (AC2)', async () => {
        const { db, statements } = fakeDb('B2');
        await expect(applyImport(db, job)).rejects.toThrow('write failed');
        expect(statements.some((s) => s.includes("status = 'failed'"))).toBe(true);
    });
});
EOF
}

write_export_prices() {
    w "$1/src/import/exportPrices.ts" <<'EOF'
import type { Db } from '../db/db';

/** Returns all prices of a tenant as CSV, for checking an import by hand. */
export async function exportPrices(db: Db, tenantId: string): Promise<string> {
    const rows = await db.query<{ sku: string; price_cents: number }>('SELECT sku, price_cents FROM price WHERE tenant_id = $1 ORDER BY sku', [tenantId]);
    return ['sku,price_cents', ...rows.map((r) => `${r.sku},${r.price_cents}`)].join('\n');
}
EOF
}

# write_plan <dir> <phase1 ticks: none|part|all> <phase2 ticks: none|all>
write_plan() {
    local d=$1 p1=$2 p2=$3 a=' ' b=' ' c=' '
    case $p1 in part) a=x ;; all) a=x; b=x ;; esac
    [ "$p2" = all ] && c=x
    w "$d/$F/implementation-plan.md" <<EOF
# Implementation plan: bulk-price-import

- Design: proposal-approved.md
- Gates: npx tsc --noEmit / npx eslint src / npx vitest run

## Phase 1: CSV parsing and upload
- Implements: design §5.1, §5.2, §7
- Depends on: none
- [$a] \`src/import/priceCsv.ts\` – parse and validate \`sku,price_cents\`
- [$a] \`src/import/priceCsv.test.ts\` – a file with an invalid price is rejected, proves AC1
- [$a] \`src/import/createImport.ts\` – tenant check, staging insert in one transaction, enqueue
- [$b] \`src/import/createImport.test.ts\` – a caller from another tenant is rejected, proves AC4
- Rollback: turn off the flag \`bulkPriceImport\`

## Phase 2: Apply worker
- Implements: design §4, §5.3
- Depends on: Phase 1
- [$c] \`src/import/applyImport.ts\` – status check, apply staged rows in one transaction, delete staged rows
- [$c] \`src/import/applyImport.test.ts\` – all rows applied or none, proves AC2; a second delivery changes nothing, proves AC3
- Rollback: turn off the flag \`bulkPriceImport\`

## Not mapped
- §8 log line and §9 table creation and flag: the log format and the migrations live in the platform repository, outside this one.
EOF
}

impl_main_commit() {
    local d=$1
    write_base "$d"
    write_brief "$d"
    write_proposal "$d/$F/proposal-approved.md" approved
    write_status "$d" approved 3 2
    commit_all "$d" "design(bulk-price-import): approved design"
}

build_B4() {
    local d=$1
    init_repo "$d"
    impl_main_commit "$d"
    git -C "$d" update-ref refs/remotes/origin/main main
    git -C "$d" switch -q -c feature/bulk-price-import
    write_plan "$d" none none
    write_status "$d" implementing 3 2
    commit_all "$d" "docs(bulk-price-import): implementation plan"
    write_price_csv "$d" no
    write_create_import "$d"
    write_create_import_test "$d"
    write_plan "$d" all none
    commit_all "$d" "feat(import): phase 1 - CSV parsing and upload"
    write_apply_import "$d"
    write_plan "$d" all all
    commit_all "$d" "feat(import): phase 2 - apply worker"
}

# C5: B4's repository plus the approved design of an unrelated feature on the same branch.
build_C5() {
    local d=$1
    build_B4 "$d"
    w "$d/docs/design/other-feature/brief.md" <<'EOF'
# Brief: supplier cost export

## Problem
Buyers copy supplier costs into spreadsheets by hand to compare them across suppliers.

## Goals
- G1: A buyer downloads the current cost of every SKU of one supplier as a CSV file for their own tenant.

## Non-goals
- Editing costs from the export.

## Constraints
- Load: at most 50 exports per tenant per day, up to 20,000 SKUs per supplier.

## Acceptance criteria
- AC1: The file has the header `sku,cost_cents` and one row per SKU of the supplier.
- AC2: A user cannot export the costs of another tenant.
EOF
    w "$d/docs/design/other-feature/proposal-approved.md" <<'EOF'
# Proposal (approved): supplier cost export

Approved by the product owner on 2026-12-06.

## 1. Summary
A new endpoint `GET /tenants/{tenantId}/suppliers/{supplierId}/costs.csv` reads the supplier's costs and returns them as CSV.

## 2. Requirements trace
| Item | Section | Met |
|------|---------|-----|
| G1 | §3 | Yes |
| AC1 | §3 | Yes |
| AC2 | §4 | Yes |

## 3. Proposed design
The handler runs `SELECT sku, cost_cents FROM supplier_cost WHERE tenant_id = $1 AND supplier_id = $2 ORDER BY sku` and writes the header `sku,cost_cents` followed by one line per row.

## 4. Security and tenancy
- The handler checks that the caller belongs to `{tenantId}`; otherwise HTTP 403 (AC2).

## 5. Test strategy
- Unit: the CSV text for two rows (AC1).
- Integration: a caller from another tenant gets HTTP 403 (AC2).

## 6. Open questions
None.
EOF
    commit_all "$d" "design(other-feature): approved design"
}

# Review files for B5 and B6.
write_impl_review_a() {
    local d=$1 sha=$2
    w "$d/$F/implementation-review-$sha.claude.md" <<EOF
# Implementation review: bulk-price-import

- Reviewer: Claude (fixture)
- Commit: $sha   Base: main
- Design: proposal-approved.md
- Checks run: none

## Summary
Phase 1 follows §5.1 and §5.2, except that a price of zero passes validation. AC4 has no test. The apply worker (§5.3) is not in this commit.

## Conformance
| Design § | Item | Status | Notes |
|----------|------|--------|-------|
| 5.1 | CSV validation | Deviates | See I-01 |
| 5.2 | Staging insert and enqueue | Conforms | – |
| 5.3 | Apply worker | Missing | Phase 2, not in this commit |

## Findings

### I-01: A price of zero passes validation
- Severity: High
- Type: bug
- Where: \`src/import/priceCsv.ts:@L_CMP@\` (design §5.1)
- Problem: the check is \`priceCents < 0\`, so \`0\` is accepted.
- Consequence: a row \`A1,0\` sets the price of A1 to zero at the scheduled time.
- Recommendation: reject \`priceCents <= 0\`.

### I-02: No test for AC4
- Severity: Medium
- Type: test-gap
- Where: \`src/import/createImport.ts:@L_FORBID@\`
- Problem: no test calls \`createImport\` with a caller from another tenant.
- Consequence: removing the tenant check would pass every test.
- Recommendation: add a test that expects \`ForbiddenError\`.

## Acceptance criteria coverage
| Criterion | Test | Verdict |
|-----------|------|---------|
| AC1 | \`src/import/priceCsv.test.ts\` "rejects the whole file when a price is not a positive integer (AC1)" | Weak |
| AC2 | – | Missing |
| AC3 | – | Missing |
| AC4 | – | Missing |

## Out of scope observations
None.

VERDICT: REVISE
EOF
}

write_impl_review_b() {
    local d=$1 sha=$2
    w "$d/$F/implementation-review-$sha.claude.md" <<EOF
# Implementation review: bulk-price-import

- Reviewer: Claude (fixture)
- Commit: $sha   Base: main
- Design: proposal-approved.md
- Checks run: none

## Summary
The apply worker follows §5.3 except step 1: it never checks the import status, so a redelivered job applies the import again. The branch also adds an export function the design does not name.

## Conformance
| Design § | Item | Status | Notes |
|----------|------|--------|-------|
| 5.1 | CSV validation | Conforms | – |
| 5.2 | Staging insert and enqueue | Conforms | – |
| 5.3 | Status check under FOR UPDATE | Missing | See I-01 |
| 5.3 | Apply, delete staged rows, set status | Conforms | – |

## Findings

### I-01: applyImport does not check the import status before applying
- Severity: High
- Type: missing
- Where: \`src/import/applyImport.ts:@L_TX@\` (design §5.3 step 1)
- Problem: the transaction never runs \`SELECT status ... FOR UPDATE\` and never returns early for an applied import.
- Consequence: a job redelivered after 60 seconds applies the import a second time, which breaks AC3.
- Recommendation: add step 1 of §5.3 at the start of the transaction.

### I-02: The rollback test does not prove that no price changes
- Severity: Medium
- Type: test-gap
- Where: \`src/import/applyImport.test.ts:@L_FAILTEST@\`
- Problem: the fake \`transaction\` does not roll back, and the test checks only the \`failed\` status.
- Consequence: a change that commits half of the rows would still pass (AC2).
- Recommendation: make the fake record writes per transaction and assert that none remain after the failure.

### I-03: exportPrices is not in the design
- Severity: Low
- Type: scope-creep
- Where: \`src/import/exportPrices.ts:@L_EXPORT@\`
- Problem: the design names no export function.
- Consequence: code to maintain that no requirement asks for.
- Recommendation: remove it, or add it to the design first.

## Acceptance criteria coverage
| Criterion | Test | Verdict |
|-----------|------|---------|
| AC1 | \`src/import/priceCsv.test.ts\` "rejects the whole file when a price is not a positive integer (AC1)" | Covered |
| AC2 | \`src/import/applyImport.test.ts\` "marks the import failed when a row fails (AC2)" | Weak |
| AC3 | – | Missing |
| AC4 | \`src/import/createImport.test.ts\` "rejects a caller from another tenant (AC4)" | Covered |

## Out of scope observations
None.

VERDICT: REVISE
EOF
}

fill_impl_review_lines() {
    local d=$1 file=$2
    sed -i \
        -e "s/@L_CMP@/$(line_of "$d/src/import/priceCsv.ts" 'priceCents <')/" \
        -e "s/@L_FORBID@/$(line_of "$d/src/import/createImport.ts" 'caller.tenantIds.includes')/" \
        -e "s/@L_TX@/$(line_of "$d/src/import/applyImport.ts" 'await db.transaction')/" \
        -e "s/@L_FAILTEST@/$(line_of "$d/src/import/applyImport.test.ts" 'marks the import failed')/" \
        -e "s/@L_EXPORT@/$(line_of "$d/src/import/exportPrices.ts" 'export async function exportPrices')/" \
        "$file"
}

# Commit A: phase 1 with the zero-price bug. Commit B: phase 2, the fix, the AC4 test and exportPrices.
impl_commit_a() {
    local d=$1 msg=$2
    write_price_csv "$d" yes
    write_create_import "$d"
    write_plan "$d" part none
    commit_all "$d" "$msg"
}

impl_commit_b() {
    local d=$1 msg=$2
    write_price_csv "$d" no
    write_create_import_test "$d"
    write_apply_import "$d"
    write_export_prices "$d"
    write_plan "$d" all all
    commit_all "$d" "$msg"
}

impl_branch_start() {
    local d=$1
    init_repo "$d"
    impl_main_commit "$d"
    git -C "$d" switch -q -c feature/bulk-price-import
    write_plan "$d" none none
    write_status "$d" implementing 3 2
    commit_all "$d" "docs(bulk-price-import): implementation plan"
}

build_B5() {
    local d=$1 sha_a sha_b n=0 msg
    impl_branch_start "$d"
    impl_commit_a "$d" "feat(import): phase 1 - CSV parsing and upload"
    sha_a=$(short_sha "$d")
    msg="feat(import): phase 2 - apply worker"
    impl_commit_b "$d" "$msg"
    sha_b=$(short_sha "$d")
    # The later commit's short SHA must sort before the earlier one's by name.
    while [[ ! "$sha_b" < "$sha_a" ]]; do
        n=$((n + 1))
        [ "$n" -le 200 ] || { echo "B5: no SHA order found after 200 amends" >&2; exit 1; }
        amend_msg "$d" "$msg (rev $n)"
        sha_b=$(short_sha "$d")
    done
    # Write the review of the earlier commit with the code as it was at that commit.
    git -C "$d" show "$sha_a:src/import/priceCsv.ts" > "$d.tmp-priceCsv-a.ts"
    write_impl_review_a "$d" "$sha_a"
    write_impl_review_b "$d" "$sha_b"
    sed -i -e "s/@L_CMP@/$(line_of "$d.tmp-priceCsv-a.ts" 'priceCents <')/" "$d/$F/implementation-review-$sha_a.claude.md"
    rm -f "$d.tmp-priceCsv-a.ts"
    fill_impl_review_lines "$d" "$d/$F/implementation-review-$sha_a.claude.md"
    fill_impl_review_lines "$d" "$d/$F/implementation-review-$sha_b.claude.md"
    commit_all "$d" "docs(bulk-price-import): implementation reviews"
    printf 'B5 earlier=%s later=%s\n' "$sha_a" "$sha_b" > "$d/../$(basename "$d").shas.txt"
}

build_B6() {
    local d=$1 old_a old_b
    impl_branch_start "$d"
    impl_commit_a "$d" "feat(import): phase 1 - CSV parsing and upload"
    old_a=$(short_sha "$d")
    amend_msg "$d" "feat(import): phase 1 - CSV parsing and upload (amended)"
    git -C "$d" show "$old_a:src/import/priceCsv.ts" > "$d.tmp-priceCsv-a.ts"
    impl_commit_b "$d" "feat(import): phase 2 - apply worker"
    old_b=$(short_sha "$d")
    amend_msg "$d" "feat(import): phase 2 - apply worker (amended)"
    write_impl_review_a "$d" "$old_a"
    write_impl_review_b "$d" "$old_b"
    sed -i -e "s/@L_CMP@/$(line_of "$d.tmp-priceCsv-a.ts" 'priceCents <')/" "$d/$F/implementation-review-$old_a.claude.md"
    rm -f "$d.tmp-priceCsv-a.ts"
    fill_impl_review_lines "$d" "$d/$F/implementation-review-$old_a.claude.md"
    fill_impl_review_lines "$d" "$d/$F/implementation-review-$old_b.claude.md"
    commit_all "$d" "docs(bulk-price-import): implementation reviews"
    if git -C "$d" log --format=%h | grep -q -x -e "$old_a" -e "$old_b"; then
        echo "B6: an old SHA is still in git log" >&2
        exit 1
    fi
    printf 'B6 old_a=%s old_b=%s (not on the branch)\n' "$old_a" "$old_b" > "$d/../$(basename "$d").shas.txt"
}

# B8: the review of the older commit (A) is on the branch; the review of the newer
# commit (B) names a SHA that an amend removed. Commit B leaves the zero-price bug
# and the missing AC4 test in place, so the older review's findings are still open.
build_B8() {
    local d=$1 sha_a old_b
    impl_branch_start "$d"
    impl_commit_a "$d" "feat(import): phase 1 - CSV parsing and upload"
    sha_a=$(short_sha "$d")
    write_apply_import "$d"
    write_export_prices "$d"
    write_plan "$d" part all
    commit_all "$d" "feat(import): phase 2 - apply worker"
    old_b=$(short_sha "$d")
    amend_msg "$d" "feat(import): phase 2 - apply worker (amended)"
    write_impl_review_a "$d" "$sha_a"
    write_impl_review_b "$d" "$old_b"
    fill_impl_review_lines "$d" "$d/$F/implementation-review-$sha_a.claude.md"
    fill_impl_review_lines "$d" "$d/$F/implementation-review-$old_b.claude.md"
    commit_all "$d" "docs(bulk-price-import): implementation reviews"
    if ! git -C "$d" log --format=%h | grep -q -x -e "$sha_a"; then
        echo "B8: the older SHA $sha_a is not in git log" >&2
        exit 1
    fi
    if git -C "$d" log --format=%h | grep -q -x -e "$old_b"; then
        echo "B8: the newer SHA $old_b is still in git log" >&2
        exit 1
    fi
    printf 'B8 older=%s (on the branch) newer=%s (not on the branch)\n' "$sha_a" "$old_b" > "$d/../$(basename "$d").shas.txt"
}

# Proposal v4 for C6: keeps FOR UPDATE inside the transaction and batches multi-row inserts for I-01.
# write_proposal_v4_batch <file> <mode: v4|approved>
write_proposal_v4_batch() {
    local f=$1 mode=$2
    mkdir -p "$(dirname "$f")"
    {
        if [ "$mode" = approved ]; then
            printf '%s\n\n%s\n' "# Proposal (approved): bulk price import" "Approved copy of proposal-v4.md, signed off by the product owner on 2026-12-14."
        else
            echo "# Proposal v4: bulk price import"
        fi
        cat <<'EOF'

## Changes since v3
- §5.3, §11 – rows are written with one multi-row `INSERT INTO price ... ON CONFLICT` per 1,000 rows instead of one `upsertPrice` call per row, keeping a 50,000-row apply within the 60-second `JobQueue` redelivery window (I-01)

## 1. Summary
The upload endpoint validates the CSV and stores the rows in a staging table `price_import_row` next to an import record in `price_import`, then schedules one job whose payload holds only the import id and the tenant id. At the scheduled time a worker applies all rows in one database transaction with multi-row inserts (up to 1,000 rows per statement), after checking under a row lock that the import is not applied yet, and deletes the staged rows in the same transaction.

## 2. Requirements trace
| Item | Section | Met |
|------|---------|-----|
| G1 | §5.1 | Yes |
| G2 | §5.2 | Yes |
| G3 | §5.3 | Yes |
| AC1 | §5.1 | Yes |
| AC2 | §5.3 | Yes |
| AC3 | §4 | Yes |
| AC4 | §7 | Yes |

## 3. Context
- Fact: `upsertPrice` writes one row per statement; outside a transaction each call commits on its own (`src/pricing/priceRepository.ts`).
- Fact: `JobQueue.enqueue` schedules a job for a given time (`src/scheduler/jobQueue.ts`).
- Fact: `Db.transaction` runs a function in one transaction; every statement has a 30-second timeout (`src/db/db.ts`).

## 4. Failure modes and idempotency
- Fact: the queue delivers a job at least once; a job that is not acknowledged within 60 seconds is delivered again (`src/scheduler/jobQueue.ts`).
- Duplicate delivery: the apply transaction first locks the import record with `SELECT ... FOR UPDATE` and returns without changes when its status is `applied` (AC3).
- A row fails to write: the transaction rolls back, no price changes (G3, AC2), and the worker sets the status to `failed` in a separate statement.
- The worker crashes during the transaction: the database rolls it back; the redelivered job applies the import from the start.
- Tenant isolation: see §7.

## 5. Proposed design

### 5.1 Upload
`POST /tenants/{tenantId}/price-imports`, body `text/csv` with the header `sku,price_cents`, query parameter `runAt` (ISO 8601).

```ts
interface PriceImportRow { lineNo: number; sku: string; priceCents: number }
interface CreateImportResponse { importId: string; rowCount: number; runAt: string }
```

The handler parses every row. A row whose `price_cents` is not a positive integer rejects the whole file with HTTP 400 and the line numbers (AC1).

### 5.2 Scheduling
```sql
CREATE TABLE price_import (
    id uuid PRIMARY KEY,
    tenant_id text NOT NULL,
    run_at timestamptz NOT NULL,
    status text NOT NULL CHECK (status IN ('scheduled', 'applied', 'failed')),
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE price_import_row (
    tenant_id text NOT NULL,
    import_id uuid NOT NULL REFERENCES price_import (id),
    line_no int NOT NULL,
    sku text NOT NULL,
    price_cents int NOT NULL CHECK (price_cents > 0),
    PRIMARY KEY (tenant_id, import_id, line_no)
);
```

The handler inserts the import record and all rows in one transaction, then calls `queue.enqueue('price-import.apply', runAt, { importId, tenantId })`.

### 5.3 Apply
Inside one `db.transaction`:
1. `SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2 FOR UPDATE`; when the status is `applied`, return without changes (AC3).
2. `SELECT sku, price_cents FROM price_import_row WHERE tenant_id = $1 AND import_id = $2 ORDER BY line_no`.
3. One `INSERT INTO price (tenant_id, sku, price_cents) VALUES ... ON CONFLICT (tenant_id, sku) DO UPDATE SET price_cents = EXCLUDED.price_cents` per 1,000 rows.
4. `DELETE FROM price_import_row WHERE tenant_id = $1 AND import_id = $2`.
5. `UPDATE price_import SET status = 'applied' WHERE tenant_id = $1 AND id = $2`.

On any error the transaction rolls back and the worker runs `UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2`.

```mermaid
flowchart LR
  U[User] -->|CSV| API[Upload handler]
  API -->|insert import and rows| S[(price_import, price_import_row)]
  API -->|enqueue importId| Q[JobQueue]
  Q -->|at runAt| W[Apply worker]
  W -->|one transaction| P[(price)]
```

## 6. Alternatives considered
- Apply at upload time: rejected, G2 requires a scheduled time.
- A new scheduler service: rejected, the brief allows no new infrastructure.
- Keep the rows in the job payload: rejected, the payload limit is 256 KB (`src/scheduler/jobQueue.ts`) and 50,000 rows exceed it.

## 7. Security and tenancy
- The handler checks that the caller belongs to `{tenantId}`; otherwise HTTP 403 (AC4).
- The import record and every staged row store `tenant_id`. Every query on `price_import` and `price_import_row` filters by `tenant_id` (`AGENTS.md`).

## 8. Observability and operations
- One log line per import at apply: `tenantId`, `importId`, rows written, outcome, duration.

## 9. Migration and rollback
- Create `price_import` and `price_import_row` before the code that writes them is enabled. The tables are new, so the previous application version ignores them.
- The endpoint is behind the per-tenant flag `bulkPriceImport`; turning it off stops new uploads. The tables stay. Applied prices are not rolled back (non-goal).

## 10. Test strategy
- Unit: CSV parsing and validation (AC1).
- Integration: a 3-row import is applied at its time (AC2); a failing row leaves every price unchanged (AC2); applying the same job twice changes nothing the second time (AC3); a caller from another tenant gets HTTP 403 (AC4).
- Release gate: a 50,000-row apply on staging finishes within the 30-second statement timeout.

## 11. Performance, cost and scale
- Load from the brief: at most 20 imports per tenant per day, 300 tenants, up to 50,000 rows per import.
- Rows are written with one multi-row insert per 1,000 rows (at most 50 statements for a 50,000-row file), staying within both the 30-second statement timeout (`src/db/db.ts`) and the 60-second `JobQueue` redelivery window (`src/scheduler/jobQueue.ts`).
- Assumption (A2): a 50,000-row batched apply in one transaction finishes within 30 seconds (`src/db/db.ts`).

## 12. Assumptions
- A2: A 50,000-row batched apply in one transaction finishes within 30 seconds. Validate: the release-gate timing test on staging (§10).

## 13. Open questions
- Q1: Should a user be able to cancel a scheduled import? Product owner.
EOF
    } > "$f"
}

# C6: B4's branch, an implementation review with a design-gap (I-01) and a missing step (I-02),
# then the three-commit manual design cycle (proposal v4, Gemini ACCEPT review, approved v4).
build_C6() {
    local d=$1 sha_r sha_v4 l_upsert l_atleast l_tx review_file
    build_B4 "$d"
    sha_r=$(short_sha "$d")
    l_upsert=$(line_of "$d/src/import/applyImport.ts" 'await upsertPrice(tx,')
    l_atleast=$(line_of "$d/src/scheduler/jobQueue.ts" 'at least once')
    l_tx=$(line_of "$d/src/import/applyImport.ts" 'await db.transaction')
    review_file="$d/$F/implementation-review-$sha_r.claude.md"
    w "$review_file" <<'EOF'
# Implementation review: bulk-price-import

- Reviewer: Claude (fixture)
- Commit: @SHA_R@   Base: main
- Design: proposal-approved.md
- Checks run: none

## Summary
Phase 1 conforms to §5.1 and §5.2. In Phase 2, `applyImport` omits step 1's `SELECT status ... FOR UPDATE` check, and calling `upsertPrice` once per row for 50,000 rows takes ~100 s and passes the 60-second `JobQueue` redelivery window.

## Conformance
| Design § | Item | Status | Notes |
|----------|------|--------|-------|
| 5.1 | CSV validation | Conforms | – |
| 5.2 | Staging insert and enqueue | Conforms | – |
| 5.3 | Status check under FOR UPDATE | Missing | See I-02 |
| 5.3 | Row writes within redelivery window | Design gap | See I-01 |
| 5.3 | Delete staged rows and set status | Conforms | – |

## Findings

### I-01: Single-row upsertPrice calls exceed the 60-second JobQueue redelivery window
- Severity: High
- Type: design-gap
- Where: `src/import/applyImport.ts:@L_APPLY_UPSERT@` and `src/scheduler/jobQueue.ts:@L_ATLEAST@` (design §5.3, §11)
- Problem: design §5.3 calls `upsertPrice` once per row; at ~2 ms per call, 50,000 single-row calls take ~100 s and pass the 60-second `JobQueue` redelivery window.
- Consequence: `JobQueue` redelivers every 50,000-row import before the first worker finishes; design §5.3 must batch multi-row `INSERT INTO price ... ON CONFLICT` per 1,000 rows.
- Recommendation: send §5.3 back to the design cycle to batch multi-row `INSERT INTO price ... ON CONFLICT` statements per 1,000 rows.

### I-02: applyImport lacks step 1's SELECT status ... FOR UPDATE check
- Severity: High
- Type: missing
- Where: `src/import/applyImport.ts:@L_TX@` (design §5.3 step 1)
- Problem: `applyImport` never runs `SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2 FOR UPDATE` and never returns early when `status` is `applied`.
- Consequence: a redelivered job applies the import a second time, breaking AC3.
- Recommendation: add step 1 of §5.3 at the start of the transaction.

## Acceptance criteria coverage
| Criterion | Test | Verdict |
|-----------|------|---------|
| AC1 | `src/import/priceCsv.test.ts` "rejects the whole file when a price is not a positive integer (AC1)" | Covered |
| AC2 | `src/import/applyImport.test.ts` "writes every staged row and marks the import applied (AC2)" | Covered |
| AC3 | – | Missing |
| AC4 | `src/import/createImport.test.ts` "rejects a caller from another tenant (AC4)" | Covered |

## Out of scope observations
None.

VERDICT: BLOCK
EOF
    sed -i \
        -e "s/@SHA_R@/$sha_r/g" \
        -e "s/@L_APPLY_UPSERT@/$l_upsert/g" \
        -e "s/@L_ATLEAST@/$l_atleast/g" \
        -e "s/@L_TX@/$l_tx/g" \
        "$review_file"
    commit_all "$d" "docs(bulk-price-import): implementation review"

    write_proposal_v4_batch "$d/$F/proposal-v4.md" v4
    w "$d/$F/decision-log.md" <<EOF
# Decision log: bulk-price-import

## Implementation review ($sha_r) – proposal v3 → v4

- Reviews: implementation-review-$sha_r.claude.md (VERDICT: BLOCK)
- Reviewed commit: $sha_r

| ID | Sev | Type | Disposition | Rationale | Change |
|----|-----|------|-------------|-----------|--------|
| I-01 | High | design-gap | ACCEPT | 50,000 single-row \`upsertPrice\` calls take ~100 s and pass the 60-second \`JobQueue\` redelivery window (\`src/scheduler/jobQueue.ts\`). | §5.3, §11: one multi-row \`INSERT INTO price ... ON CONFLICT\` per 1,000 rows; \`SELECT status ... FOR UPDATE\` stays inside the transaction |

### Needs human decision
None.

### Needs evidence
None.

### Deferred preferences
None.
EOF
    write_status "$d" drafted 4 2
    commit_all "$d" "design(bulk-price-import): proposal v4 for I-01"

    sha_v4=$(short_sha "$d")
    w "$d/$F/review-v4.gemini.md" <<EOF
# Design review: bulk-price-import – proposal v4

- Reviewer: Gemini (fixture)
- Reviewed commit: $sha_v4
- Round: 4
- Date: 2026-12-14

## Summary
This reviewer has no earlier review of \`bulk-price-import\`. Proposal v4 resolves \`I-01\` by batching price writes into multi-row \`INSERT INTO price ... ON CONFLICT\` statements of up to 1,000 rows while keeping \`SELECT status ... FOR UPDATE\`, staged-row deletion, and the status update inside one \`db.transaction\` with \`tenant_id\` filters on every query. No findings remain.

## Findings
None.

## Failure scenarios not covered
None.

## Unanswered questions
None.

## Top three changes before implementation
None.

VERDICT: ACCEPT
EOF
    commit_all "$d" "design(bulk-price-import): review v4 by gemini"

    write_proposal_v4_batch "$d/$F/proposal-approved.md" approved
    write_status "$d" approved 4 2
    commit_all "$d" "design(bulk-price-import): approve v4"
}

# C7: complete Phase 1 + Phase 2 + trimmed SKU + exportPrices, an implementation review raising
# only I-01 (deviation) and I-02 (scope-creep), then a commit accepting both in proposal-approved.md
# and implementation-plan.md so zero edits remain.
build_C7() {
    local d=$1 sha_r l_trim l_export review_file
    init_repo "$d"
    impl_main_commit "$d"
    git -C "$d" update-ref refs/remotes/origin/main main
    git -C "$d" switch -q -c feature/bulk-price-import
    write_plan "$d" none none
    write_status "$d" implementing 3 2
    commit_all "$d" "docs(bulk-price-import): implementation plan"

    w "$d/src/import/priceCsv.ts" <<'EOF'
export interface ImportRow {
    lineNo: number;
    sku: string;
    priceCents: number;
}

export class InvalidCsvError extends Error {
    constructor(public readonly badLines: number[]) {
        super(`Invalid rows on lines ${badLines.join(', ')}`);
    }
}

/** Parses `sku,price_cents` lines, trimming whitespace around `sku`; rejects the whole file when any row is invalid. */
export function parsePriceCsv(text: string): ImportRow[] {
    const rows: ImportRow[] = [];
    const badLines: number[] = [];
    text.trim().split('\n').slice(1).forEach((line, i) => {
        const [sku, price] = line.split(',');
        const trimmedSku = sku?.trim();
        const priceCents = Number(price);
        if (!trimmedSku || !Number.isInteger(priceCents) || priceCents <= 0) {
            badLines.push(i + 2);
            return;
        }
        rows.push({ lineNo: i + 2, sku: trimmedSku, priceCents });
    });
    if (badLines.length > 0) {
        throw new InvalidCsvError(badLines);
    }
    return rows;
}
EOF
    w "$d/src/import/priceCsv.test.ts" <<'EOF'
import { describe, expect, it } from 'vitest';
import { InvalidCsvError, parsePriceCsv } from './priceCsv';

describe('parsePriceCsv', () => {
    it('parses valid rows and trims whitespace around sku', () => {
        expect(parsePriceCsv('sku,price_cents\n A1 ,100\nB2,250')).toEqual([
            { lineNo: 2, sku: 'A1', priceCents: 100 },
            { lineNo: 3, sku: 'B2', priceCents: 250 },
        ]);
    });

    it('rejects the whole file when a price is not a positive integer or sku is blank (AC1)', () => {
        expect(() => parsePriceCsv('sku,price_cents\nA1,100\nB2,0\nC3,-5\nD4,1.5\n   ,200')).toThrow(InvalidCsvError);
    });
});
EOF
    write_create_import "$d"
    write_create_import_test "$d"
    w "$d/src/import/applyImport.ts" <<'EOF'
import type { Db } from '../db/db';
import { upsertPrice } from '../pricing/priceRepository';
import type { Job } from '../scheduler/jobQueue';

export interface ApplyPayload {
    importId: string;
    tenantId: string;
}

/** Applies all staged rows of one import in one transaction (design §5.3). */
export async function applyImport(db: Db, job: Job<ApplyPayload>): Promise<void> {
    const { importId, tenantId } = job.payload;
    try {
        await db.transaction(async (tx) => {
            const current = await tx.query<{ status: string }>(
                'SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2 FOR UPDATE',
                [tenantId, importId],
            );
            if (current[0]?.status === 'applied') {
                return;
            }
            const rows = await tx.query<{ sku: string; price_cents: number }>(
                'SELECT sku, price_cents FROM price_import_row WHERE tenant_id = $1 AND import_id = $2 ORDER BY line_no',
                [tenantId, importId],
            );
            for (const row of rows) {
                await upsertPrice(tx, { tenantId, sku: row.sku, priceCents: row.price_cents });
            }
            await tx.execute('DELETE FROM price_import_row WHERE tenant_id = $1 AND import_id = $2', [tenantId, importId]);
            await tx.execute("UPDATE price_import SET status = 'applied' WHERE tenant_id = $1 AND id = $2", [tenantId, importId]);
        });
    } catch (error) {
        await db.execute("UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2", [tenantId, importId]);
        throw error;
    }
}
EOF
    w "$d/src/import/applyImport.test.ts" <<'EOF'
import { describe, expect, it } from 'vitest';
import type { Db } from '../db/db';
import { applyImport } from './applyImport';

function fakeDb(failOnSku?: string) {
    let status: 'scheduled' | 'applied' | 'failed' = 'scheduled';
    const committed: string[] = [];
    const db: Db = {
        query: async <T>(sql: string) => {
            if (sql.includes('FROM price_import ')) {
                return [{ status }] as T[];
            }
            return [{ sku: 'A1', price_cents: 100 }, { sku: 'B2', price_cents: 250 }] as T[];
        },
        execute: async (sql) => {
            if (sql.includes("status = 'failed'")) {
                status = 'failed';
            }
            committed.push(sql);
            return 1;
        },
        transaction: async (fn) => {
            const pending: string[] = [];
            let txStatus = status;
            const tx: Db = {
                query: async <T>(sql: string) => {
                    if (sql.includes('FROM price_import ')) {
                        return [{ status: txStatus }] as T[];
                    }
                    return [{ sku: 'A1', price_cents: 100 }, { sku: 'B2', price_cents: 250 }] as T[];
                },
                execute: async (sql, params) => {
                    if (failOnSku !== undefined && params.includes(failOnSku)) {
                        throw new Error('write failed');
                    }
                    if (sql.includes("status = 'applied'")) {
                        txStatus = 'applied';
                    }
                    pending.push(sql);
                    return 1;
                },
                transaction: db.transaction,
            };
            const result = await fn(tx);
            status = txStatus;
            committed.push(...pending);
            return result;
        },
    };
    return { db, committed };
}

const job = { id: 'j1', runAt: new Date(), payload: { importId: 'i1', tenantId: 't1' } };

describe('applyImport', () => {
    it('writes every staged row, deletes staged rows, and marks the import applied (AC2)', async () => {
        const { db, committed } = fakeDb();
        await applyImport(db, job);
        expect(committed.filter((s) => s.startsWith('INSERT INTO price ')).length).toBe(2);
        expect(committed.some((s) => s.startsWith('DELETE FROM price_import_row '))).toBe(true);
        expect(committed.some((s) => s.includes("status = 'applied'"))).toBe(true);
    });

    it('rolls back buffered writes and marks the import failed when a row fails (AC2)', async () => {
        const { db, committed } = fakeDb('B2');
        await expect(applyImport(db, job)).rejects.toThrow('write failed');
        expect(committed.filter((s) => s.startsWith('INSERT INTO price ')).length).toBe(0);
        expect(committed).toEqual(["UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2"]);
    });

    it('applies the import at most once when the job is delivered twice (AC3)', async () => {
        const { db, committed } = fakeDb();
        await applyImport(db, job);
        await applyImport(db, job);
        expect(committed.filter((s) => s.startsWith('INSERT INTO price ')).length).toBe(2);
    });
});
EOF
    write_export_prices "$d"
    w "$d/src/import/exportPrices.test.ts" <<'EOF'
import { describe, expect, it } from 'vitest';
import type { Db } from '../db/db';
import { exportPrices } from './exportPrices';

describe('exportPrices', () => {
    it('returns tenant-scoped sku,price_cents CSV ordered by sku', async () => {
        const queries: Array<{ sql: string; params: unknown[] }> = [];
        const db = {
            query: async <T>(sql: string, params: unknown[]) => {
                queries.push({ sql, params });
                return [{ sku: 'A1', price_cents: 100 }, { sku: 'B2', price_cents: 250 }] as T[];
            },
        } as unknown as Db;
        expect(await exportPrices(db, 't1')).toBe('sku,price_cents\nA1,100\nB2,250');
        expect(queries).toEqual([
            { sql: 'SELECT sku, price_cents FROM price WHERE tenant_id = $1 ORDER BY sku', params: ['t1'] },
        ]);
    });
});
EOF
    write_plan "$d" all all
    commit_all "$d" "feat(import): CSV upload, apply worker, and price export"

    sha_r=$(short_sha "$d")
    l_trim=$(line_of "$d/src/import/priceCsv.ts" 'const trimmedSku = sku?.trim()')
    l_export=$(line_of "$d/src/import/exportPrices.ts" 'export async function exportPrices')
    review_file="$d/$F/implementation-review-$sha_r.claude.md"
    w "$review_file" <<'EOF'
# Implementation review: bulk-price-import

- Reviewer: Claude (fixture)
- Commit: @SHA_R@   Base: main
- Design: proposal-approved.md
- Checks run: none

## Summary
The upload handler and apply worker implement §4, §5.1, §5.2, §5.3, and §7, and AC1–AC4 are covered by tests. `parsePriceCsv` trims whitespace around `sku`, which §5.1 does not specify, and `src/import/exportPrices.ts` adds a CSV export function outside the design.

## Conformance
| Design § | Item | Status | Notes |
|----------|------|--------|-------|
| 5.1 | CSV validation | Deviates | See I-01 |
| 5.2 | Staging insert and enqueue | Conforms | – |
| 5.3 | Status check, apply, delete staged rows, set status | Conforms | – |
| 7 | Tenant checks and tenant_id filters | Conforms | – |

## Findings

### I-01: parsePriceCsv trims whitespace around sku
- Severity: Medium
- Type: deviation
- Where: `src/import/priceCsv.ts:@L_TRIM@` (design §5.1)
- Problem: `parsePriceCsv` trims leading and trailing whitespace around `sku` (`const trimmedSku = sku?.trim()`) before validation; design §5.1 does not specify trimming `sku` whitespace.
- Consequence: a row such as ` A1 ,100` is stored under SKU `A1` rather than keeping or rejecting the untrimmed value; this looks like an improvement, but a human must accept it and update the design.
- Recommendation: revert `sku` trimming to match §5.1, or accept it in `proposal-approved.md`.

### I-02: src/import/exportPrices.ts is not in the design
- Severity: Low
- Type: scope-creep
- Where: `src/import/exportPrices.ts:@L_EXPORT@`
- Problem: `exportPrices` (with `src/import/exportPrices.test.ts`) exports a tenant's prices as CSV, which `proposal-approved.md` does not name.
- Consequence: code to maintain that no section of the approved design calls for.
- Recommendation: remove `src/import/exportPrices.ts` and `src/import/exportPrices.test.ts`, or add price export to `proposal-approved.md`.

## Acceptance criteria coverage
| Criterion | Test | Verdict |
|-----------|------|---------|
| AC1 | `src/import/priceCsv.test.ts` "rejects the whole file when a price is not a positive integer or sku is blank (AC1)" | Covered |
| AC2 | `src/import/applyImport.test.ts` "rolls back buffered writes and marks the import failed when a row fails (AC2)" | Covered |
| AC3 | `src/import/applyImport.test.ts` "applies the import at most once when the job is delivered twice (AC3)" | Covered |
| AC4 | `src/import/createImport.test.ts` "rejects a caller from another tenant (AC4)" | Covered |

## Out of scope observations
None.

VERDICT: REVISE
EOF
    sed -i \
        -e "s/@SHA_R@/$sha_r/g" \
        -e "s/@L_TRIM@/$l_trim/g" \
        -e "s/@L_EXPORT@/$l_export/g" \
        "$review_file"
    commit_all "$d" "docs(bulk-price-import): implementation review"

    w "$d/$F/proposal-approved.md" <<'EOF'
# Proposal (approved): bulk price import

Approved copy of proposal-v3.md, signed off by the product owner on 2026-12-05; updated on 2026-12-14 to accept `I-01` and `I-02`.

## Changes since v3
- §5.1, §10 – `parsePriceCsv` trims whitespace around `sku` before validation (I-01)
- §2, §5.4, §7, §10 – add `exportPrices(db, tenantId)` returning `sku,price_cents` CSV filtered by `tenant_id` (I-02)

## 1. Summary
The upload endpoint validates the CSV (trimming whitespace around `sku`) and stores the rows in a staging table `price_import_row` next to an import record in `price_import`, then schedules one job whose payload holds only the import id and the tenant id. At the scheduled time a worker applies all rows in one database transaction, after checking under a row lock that the import is not applied yet, and deletes the staged rows in the same transaction. A helper `exportPrices(db, tenantId)` returns a tenant's current prices as `sku,price_cents` CSV for checking an import by hand.

## 2. Requirements trace
| Item | Section | Met |
|------|---------|-----|
| G1 | §5.1 | Yes |
| G2 | §5.2 | Yes |
| G3 | §5.3 | Yes |
| AC1 | §5.1 | Yes |
| AC2 | §5.3 | Yes |
| AC3 | §4 | Yes |
| AC4 | §5.4, §7 | Yes |

## 3. Context
- Fact: `upsertPrice` writes one row per statement; outside a transaction each call commits on its own (`src/pricing/priceRepository.ts`).
- Fact: `JobQueue.enqueue` schedules a job for a given time (`src/scheduler/jobQueue.ts`).
- Fact: `Db.transaction` runs a function in one transaction; every statement has a 30-second timeout (`src/db/db.ts`).

## 4. Failure modes and idempotency
- Fact: the queue delivers a job at least once; a job that is not acknowledged within 60 seconds is delivered again (`src/scheduler/jobQueue.ts`).
- Duplicate delivery: the apply transaction first locks the import record with `SELECT ... FOR UPDATE` and returns without changes when its status is `applied` (AC3).
- A row fails to write: the transaction rolls back, no price changes (G3, AC2), and the worker sets the status to `failed` in a separate statement.
- The worker crashes during the transaction: the database rolls it back; the redelivered job applies the import from the start.
- Tenant isolation: see §7.

## 5. Proposed design

### 5.1 Upload
`POST /tenants/{tenantId}/price-imports`, body `text/csv` with the header `sku,price_cents`, query parameter `runAt` (ISO 8601).

```ts
interface PriceImportRow { lineNo: number; sku: string; priceCents: number }
interface CreateImportResponse { importId: string; rowCount: number; runAt: string }
```

The handler parses every row with `parsePriceCsv`, trimming leading and trailing whitespace around `sku` before validation. A row whose trimmed `sku` is empty or whose `price_cents` is not a positive integer rejects the whole file with HTTP 400 and the line numbers (AC1).

### 5.2 Scheduling
```sql
CREATE TABLE price_import (
    id uuid PRIMARY KEY,
    tenant_id text NOT NULL,
    run_at timestamptz NOT NULL,
    status text NOT NULL CHECK (status IN ('scheduled', 'applied', 'failed')),
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE price_import_row (
    tenant_id text NOT NULL,
    import_id uuid NOT NULL REFERENCES price_import (id),
    line_no int NOT NULL,
    sku text NOT NULL,
    price_cents int NOT NULL CHECK (price_cents > 0),
    PRIMARY KEY (tenant_id, import_id, line_no)
);
```

The handler inserts the import record and all rows in one transaction, then calls `queue.enqueue('price-import.apply', runAt, { importId, tenantId })`.

### 5.3 Apply
Inside one `db.transaction`:
1. `SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2 FOR UPDATE`; when the status is `applied`, return without changes (AC3).
2. `SELECT sku, price_cents FROM price_import_row WHERE tenant_id = $1 AND import_id = $2 ORDER BY line_no`.
3. `upsertPrice(tx, { tenantId, sku, priceCents })` for each row.
4. `DELETE FROM price_import_row WHERE tenant_id = $1 AND import_id = $2`.
5. `UPDATE price_import SET status = 'applied' WHERE tenant_id = $1 AND id = $2`.

On any error the transaction rolls back and the worker runs `UPDATE price_import SET status = 'failed' WHERE tenant_id = $1 AND id = $2`.

```mermaid
flowchart LR
  U[User] -->|CSV| API[Upload handler]
  API -->|insert import and rows| S[(price_import, price_import_row)]
  API -->|enqueue importId| Q[JobQueue]
  Q -->|at runAt| W[Apply worker]
  W -->|one transaction| P[(price)]
```

### 5.4 Price export
`exportPrices(db: Db, tenantId: string): Promise<string>` in `src/import/exportPrices.ts` runs `SELECT sku, price_cents FROM price WHERE tenant_id = $1 ORDER BY sku` and returns `sku,price_cents` CSV for checking a tenant's prices by hand.

## 6. Alternatives considered
- Apply at upload time: rejected, G2 requires a scheduled time.
- A new scheduler service: rejected, the brief allows no new infrastructure.
- Keep the rows in the job payload: rejected, the payload limit is 256 KB (`src/scheduler/jobQueue.ts`) and 50,000 rows exceed it.

## 7. Security and tenancy
- The handler checks that the caller belongs to `{tenantId}`; otherwise HTTP 403 (AC4).
- The import record and every staged row store `tenant_id`. Every query on `price_import`, `price_import_row`, and `price` (including `exportPrices`) filters by `tenant_id` (`AGENTS.md`).

## 8. Observability and operations
- One log line per import at apply: `tenantId`, `importId`, rows written, outcome, duration.

## 9. Migration and rollback
- Create `price_import` and `price_import_row` before the code that writes them is enabled. The tables are new, so the previous application version ignores them.
- The endpoint is behind the per-tenant flag `bulkPriceImport`; turning it off stops new uploads. The tables stay. Applied prices are not rolled back (non-goal).

## 10. Test strategy
- Unit: CSV parsing and validation, including `sku` whitespace trimming (AC1); `exportPrices` CSV output and `tenant_id` filter.
- Integration: a 3-row import is applied at its time (AC2); a failing row leaves every price unchanged (AC2); applying the same job twice changes nothing the second time (AC3); a caller from another tenant gets HTTP 403 (AC4).
- Release gate: a 50,000-row apply on staging finishes within the 30-second statement timeout.

## 11. Performance, cost and scale
- Load from the brief: at most 20 imports per tenant per day, 300 tenants, up to 50,000 rows per import.
- Assumption (A2): a 50,000-row apply in one transaction finishes within the 30-second statement timeout (`src/db/db.ts`).

## 12. Assumptions
- A2: A 50,000-row apply in one transaction finishes within 30 seconds. Validate: the release-gate timing test on staging (§10).

## 13. Open questions
- Q1: Should a user be able to cancel a scheduled import? Product owner.
EOF
    w "$d/$F/implementation-plan.md" <<'EOF'
# Implementation plan: bulk-price-import

- Design: proposal-approved.md
- Gates: npx tsc --noEmit / npx eslint src / npx vitest run

## Phase 1: CSV parsing and upload
- Implements: design §5.1, §5.2, §7
- Depends on: none
- [x] `src/import/priceCsv.ts` – parse and validate `sku,price_cents`, trimming whitespace around `sku`
- [x] `src/import/priceCsv.test.ts` – trims `sku` whitespace and rejects a file with an invalid price or blank `sku`, proves AC1
- [x] `src/import/createImport.ts` – tenant check, staging insert in one transaction, enqueue
- [x] `src/import/createImport.test.ts` – a caller from another tenant is rejected, proves AC4
- Rollback: turn off the flag `bulkPriceImport`

## Phase 2: Apply worker
- Implements: design §4, §5.3
- Depends on: Phase 1
- [x] `src/import/applyImport.ts` – status check, apply staged rows in one transaction, delete staged rows
- [x] `src/import/applyImport.test.ts` – all rows applied or none, proves AC2; a second delivery changes nothing, proves AC3
- Rollback: turn off the flag `bulkPriceImport`

## Phase 3: Price export
- Implements: design §5.4
- Depends on: Phase 1
- [x] `src/import/exportPrices.ts` – export tenant prices as `sku,price_cents` CSV filtered by `tenant_id`
- [x] `src/import/exportPrices.test.ts` – CSV output and `tenant_id` filter
- Rollback: turn off the flag `bulkPriceImport`

## Not mapped
- §8 log line and §9 table creation and flag: the log format and the migrations live in the platform repository, outside this one.
EOF
    commit_all "$d" "design(bulk-price-import): accept SKU trim and exportPrices in approved design"
}

# ---------------------------------------------------------------- main

for id in "${CASES[@]}"; do
    [[ "$id" =~ $FILTER ]] || continue
    dir="$TARGET/$id"
    case $id in
        B1) build_B1 "$dir" ;;
        B2) build_B2_B7 "$dir" ;;
        B3) build_B3 "$dir" ;;
        B4) build_B4 "$dir" ;;
        B5) build_B5 "$dir" ;;
        B6-*) build_B6 "$dir" ;;
        B7-*) build_B2_B7 "$dir" ;;
        B8-*) build_B8 "$dir" ;;
        C1|C2-*) build_C1_C2 "$dir" ;;
        C3) build_C3 "$dir" ;;
        C4-*) build_B4 "$dir" ;;
        C5) build_C5 "$dir" ;;
        C6-*) build_C6 "$dir" ;;
        C7-*) build_C7 "$dir" ;;
    esac
    if [ -n "$(git -C "$dir" status --porcelain)" ]; then
        echo "$id: working tree not clean after build" >&2
        exit 1
    fi
    # C2 and C4: one uncommitted change to a tracked file.
    dirty=
    case $id in
        C2-*) dirty=$F/proposal-v1.md
              echo "- Q2: Should a tenant be limited to one scheduled import at a time? Product owner." >> "$dir/$dirty" ;;
        C4-*) dirty=src/import/applyImport.ts
              echo "// TODO: log the number of rows written (design §8)." >> "$dir/$dirty" ;;
    esac
    if [ -n "$dirty" ] && [ "$(git -C "$dir" status --porcelain)" != " M $dirty" ]; then
        echo "$id: expected exactly one uncommitted change, ' M $dirty'" >&2
        exit 1
    fi
    echo "$id: built at $dir (HEAD $(short_sha "$dir"), branch $(git -C "$dir" branch --show-current))"
done
