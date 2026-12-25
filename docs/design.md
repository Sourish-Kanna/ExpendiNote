# System Architecture & Design Document

## 1. Executive Overview & Goals

ExpendiNote is a minimalist personal finance tracker designed for fast daily expense logging and a
clear understanding of personal spending.

### Core Principles

- **Speed & Frictionless Logging**: Minimal steps required to record everyday transactions.
- **Privacy & Local-First**: All spending data resides locally in SQLite; data never leaves the
  device unless explicitly exported or backed up by the user.
- **Simplicity & Clarity**: Clean, intuitive Material 3 interface that keeps everyday spending easy
  to record and understand.
- **Data Integrity & Consistency**: Strict data model, centralized database ownership, and
  deterministic transaction ordering.

---

## 2. System & Screen Architecture

The application follows a layered Flutter architecture:

```
UI Layer (Screens & Widgets)
       ↓
Repository Layer (TransactionRepository, CategoryRepository, SettingsRepository)
       ↓
Service Layer (DatabaseService, BackupService, ImportService, ExportService)
       ↓
Local SQLite Database (`spending_database.db`)
```

### Layer Responsibilities

#### UI Layer (`lib/screens/`, `lib/widgets/`)

- Contains screen layouts, modal bottom sheets, dialogs, and reusable widgets.
- Observes changes via reactive notifiers (`ValueNotifier` / `ChangeNotifier`).
- Delegates data access and mutations strictly to repositories/services.

#### Repository Layer (`lib/repositories/`)

- Encapsulates queries and mutations for entities (`Transaction`, `Category`, `Settings`).
- Provides clean Dart interfaces for UI consumption.
- Coordinates database queries with model transformations.

#### Service Layer (`lib/services/`)

- **`DatabaseService`**: Centralized owner of SQLite database creation, opening, configuration
  (`PRAGMA foreign_keys = ON`), schema versioning (v5), and atomic migration handling (`onUpgrade`).
- **`BackupService`**: Manages creating full local JSON backup file exports.
- **`ImportService`**: Manages picking, parsing, validating (`ExportMigrationService`), and
  performing atomic JSON backup restores into SQLite.
- **`ExportService`**: Manages exporting transaction records into formatted CSV and PDF files.

---

## 3. Data Model & Rules

### Transaction Model (`lib/models/transaction.dart`)

- **`id`**: Autoincrement integer primary key in SQLite.
- **`title`**: String describing the transaction.
- **`amount`**: Numeric value representing spending.
- **`date`**: DateTime when the transaction actually occurred (user-selectable date/time).
- **`createdAt`**: DateTime when the transaction record was inserted/created in the application.
- **`categoryId`**: Foreign key linking to `categories.id`.
- **`description`**: Optional detailed note.
- **`includeInSpendingAnalysis`**: Boolean flag indicating whether this entry counts toward total
  spending analytics/summaries.

#### Transaction Ordering Invariant

Transaction lists and queries MUST follow deterministic ordering across all screens, exports, and
reports:

1. **Primary Key/Ordering**: Transaction `date` (chronological order, typically descending for
   activity feeds).
2. **Secondary Deterministic Key**: Transaction `id` (descending/ascending depending on view
   direction).

*Rationale*: A user may log an older transaction at a later time. Using `date` reflects real-world
chronology, while `id` provides stable, deterministic secondary tie-breaking for events occurring on
the same transaction date.

### Category Model (`lib/models/category.dart`)

- Represents spending categories (`id`, `name`, `icon`, `color`, `isPinned`, `isArchived`,
  `includeInSpendingAnalysis`, `createdAt`).
- Enforces case-insensitive uniqueness (`UNIQUE COLLATE NOCASE`).
- Category management includes pinning, editing, archiving, and category merging.

### Spending Analysis Rules (Unified Analytics Logic)

All analytics views, calculations, charts, and insights share one unified eligibility and filtering
rule via `AnalyticsService` (`lib/services/analytics_service.dart`) and
`TransactionRepository.getTransactionsInDateRange(...)`:

- **Unified Eligibility Rule**: A transaction is **included** (eligible for ordinary spending
  analysis) if and only if:
    - `transaction.includeInSpendingAnalysis == true`, **AND**
    - its linked category exists with `category.includeInSpendingAnalysis == true`.
    - Otherwise, the transaction is **excluded** (transaction flag is `false`, category flag is
      `false`, or category is missing/null).
- **No Screen-Specific Exceptions**: Category Summary, Monthly Summary, Daily Summary, Unified
  Summary, Weekly Report (where applicable), and upcoming analytics charts must follow the same
  eligibility rule rather than applying divergent per-screen rules. *(UI migration of existing
  screens is deferred to subsequent Issue #4 phases.)*
- **Three Transaction Filter Modes (`AnalyticsTransactionFilter`)**:
    - `includedOnly`: Only eligible transactions.
    - `excludedOnly`: Exact complement — only excluded transactions.
    - `all`: Both included and excluded transactions.
- **Investment Category Treatment**: `Investment` is treated as an ordinary category. It has no
  special analytics classification or override; it participates in category analysis and obeys the
  same transaction/category eligibility flags and filter modes as every other category. *(New
  `Investment` categories still seed with `includeInSpendingAnalysis = false` as their initial
  default in `DatabaseService` / `CategoryRepository`, which users may toggle.)*
- **Current-Month Date Boundaries**: Current-month analytics cover the 1st calendar day of the
  current month through today's date, inclusive (future dates excluded), and are marked
  month-to-date (`isMonthToDate` / `isPartialMonth`). Partial current months are never pro-rated,
  projected, or compared directly as though they were completed months. Historical completed months
  use full calendar-month ranges.
- **Uncategorized Transactions Constraint**: The SQLite schema (`transactions.categoryId`) is
  nullable (`FOREIGN KEY(categoryId) REFERENCES categories(id)`) and `ImportService` can leave
  `categoryId` null when a backup entry lacks a resolvable category, even though `AddSpendingScreen`
  requires users to select a category. Transactions with a null/missing category are treated as
  **excluded** under `includedOnly` (consistent with existing weekly report tests) and remain
  visible under `excludedOnly` and `all` with fallback label `'Uncategorized'`.
- **Weekly Analytics Integration**: Weekly Summary (`AnalyticsService.calculateWeeklySummary`) and
  Weekly Report (`WeeklySpendingCalculator.calculateWeeklyReport`) share the same `WeeklyDateUtils`
  Sunday-to-Saturday week definition (Sunday `00:00:00` inclusive to following Sunday `00:00:00`
  exclusive) and the same `AnalyticsTransactionFilter` eligibility modes (`includedOnly`,
  `excludedOnly`, `all`) via `TransactionRepository.getTransactionsInDateRange`. `Investment`
  continues to behave as an ordinary category in weekly analytics.
- **Small Expense Analyzer Threshold**: The small-expense threshold is caller-configurable and
  intentionally has no hardcoded currency-specific default in `AnalyticsService`.

---

## 4. Reactive State & Navigation

- **Reactive Refresh**: UI screens maintain state synchronization using lightweight notifiers (e.g.,
  `_refreshNotifier = ValueNotifier<int>(0)`).
- **Cross-Screen Consistency**: When a transaction or category is modified/deleted in a detail or
  edit screen, returning `true` triggers a bump to `_refreshNotifier`, reloading the dependent
  views.
- **Navigation Responsibilities**: Screen navigation delegates route pushes and arguments via
  standard Flutter Navigator patterns.

---

## 5. Database Architecture & Migration Philosophy

- **Centralized Ownership**: `DatabaseService` is the single owner of schema creation and database
  migrations.
- **Upgrade Operations**: Database versioning is incremental (v1 → v2 → v3 → v4 → v5). Migrations
  run within `onUpgrade`.
- **Foreign Keys**: Enforced via `PRAGMA foreign_keys = ON`.
- **Indexes**: Explicit indexes created on `transactions(date)`, `transactions(categoryId)`, and
  `categories(name)`.
- **No Direct Schema Manipulation Elsewhere**: Repositories and screens MUST NOT issue raw
  `CREATE TABLE` or schema-altering SQL outside of `DatabaseService`.

---

## 6. Backup, Restore, and Export Architecture

### Backup & Restore

- Full database state export is generated as a structured JSON file via `BackupService`.
- Restore picking, JSON migration, validation, and database insertion are executed via
  `ImportService`.
- Restore supports only **Replace Existing Data**. After explicit user confirmation and backup
  validation, transactions, categories, and settings are replaced inside one atomic database
  transaction.
- Built-in categories are recreated when a compatible legacy backup omits them. Any restore failure
  rolls back the transaction so the previous local data remains intact.

### Export Architecture

- **Supported Formats**: CSV, JSON, XLSX, and PDF via `ExportService`.
- **Read-Only Generation**: `generateBytes()` filters and sorts in-memory transaction data and
  returns bytes without saving files or mutating the database. `export()` saves those bytes with
  format-specific extension and MIME metadata.
- **Date Filtering**: Supports last 7, 30, and 90 days and selected calendar months. Arbitrary
  custom date range selection is excluded unless explicitly added to the core feature set.

---

## 7. Important Architectural Invariants

1. **No Application Code in Docs**: Keep documentation separate from application source code
   (`lib/`).
2. **Layer Isolation**: UI widgets must not execute direct SQLite SQL queries.
3. **Deterministic Ordering**: Always order transaction queries by `date`, then `id`.
4. **Migration Safety**: Migration exception handling MUST allow errors to propagate so failed
   migrations rollback atomically.
