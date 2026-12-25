# Future Idea: SMS-Based Transaction Detection

**Status:** On hold — idea documented for future consideration; not approved for implementation.

## Summary

Explore an Android feature that detects transaction-related SMS alerts from banks and payment
services, extracts transaction details, suggests an expense category, and presents the result to the
user for review.

The goal is to reduce manual expense entry in ExpendiNote.

## Proposed User Flow

1. The user explicitly enables the feature and grants any required Android permission.
2. ExpendiNote receives a new SMS and filters for likely financial transaction alerts.
3. A local parser attempts to extract the amount, merchant or description, transaction date,
   transaction type, and reference number where available.
4. A potential transaction is saved separately as **pending**.
5. When the user opens ExpendiNote, pending detections are shown for review.
6. The user can edit, categorize, confirm, or reject each detection.
7. Only confirmed items are added to the normal transaction history.

## Initial Scope to Consider

- Android first; no assumption of equivalent iOS inbox access.
- Process new incoming messages only in the initial version. Historical SMS import is out of initial
  scope.
- Prefer on-device processing; do not upload complete SMS messages or inbox contents.
- Support transaction debit and credit alerts, with category suggestions based on
  merchant/description and the user's existing categories.
- Keep detected/pending items separate from confirmed transactions.
- Allow the user to disable the feature and revoke access.

## Technical Areas to Investigate

- Android SMS reception through a native Android component (for example, a Kotlin BroadcastReceiver)
  integrated with the Flutter application.
- Android permission requirements, background execution behaviour, and device/OEM differences.
- Bank- and provider-specific SMS formats; avoid relying on a single regular expression.
- Parsing amount, merchant, date, debit/credit direction, account hint, and transaction reference
  where available.
- Duplicate detection when the same payment generates alerts from multiple sources.
- Correct handling of failed transactions, reversals, refunds, cash withdrawals, account transfers,
  and credit-card bill payments.
- Merchant-to-category suggestions using existing category management, with user corrections
  available.
- A pending-detection data model and database migration, while keeping DatabaseService as the owner
  of schema creation and migration logic.
- Lifecycle handling when an SMS arrives while the app is not running.

## Policy, Privacy, and Product Risks

**Google Play SMS permission approval is a key dependency.** Google Play restricts SMS permissions
but has exception categories that may cover qualifying SMS-based money-management functionality.
ExpendiNote must not assume eligibility or approval. Before implementation, verify the current
policy, required declaration and review process, user-facing disclosures, and Data Safety
requirements.

Other considerations:

- Request only permissions genuinely required for the approved feature.
- Explain clearly why access is needed and obtain explicit user consent.
- Process messages locally wherever possible and retain only the minimum transaction data needed.
- Do not store or process OTPs, promotional messages, or unrelated SMS content.
- Do not send raw SMS content to analytics or crash-reporting services.
- Notification-listener access may be evaluated as a separate alternative, not as a way to bypass
  SMS permission restrictions.
- SMS alerts are not guaranteed for every transaction; the feature cannot promise complete
  transaction coverage.

## Suggested Future Development Phases

1. **Feasibility proof of concept:** Validate permission/policy eligibility and test receiving and
   parsing representative Indian bank/UPI SMS formats on Android.
2. **Detection engine:** Add filtering, format-specific parsers, duplicate handling, and
   refund/reversal classification.
3. **Data integration:** Design pending-detection storage and a safe path to create regular
   transactions only after confirmation.
4. **User experience:** Add permission onboarding, settings, pending review, edit, confirm, and
   reject flows.
5. **Validation and release:** Test across banks, UPI providers, dual-SIM devices, app lifecycle
   states, and Android versions; complete required policy review.

## Conditions Before Resuming

Do not begin implementation until the feature is explicitly taken off hold. When reconsidered:

- Re-check current Google Play policy and establish a credible permission approval path.
- Build a small Android proof of concept before committing to the full feature.
- Test representative real-world SMS formats with sensitive details removed.
- Define duplicate, refund, reversal, transfer, and credit-card accounting behaviour.
- Agree on the confirmation model. The initial recommendation is **review and confirm**, not
  automatic insertion into the user's financial records.

## Current Decision

This is a documented future idea only. It is not part of the active implementation scope or an
approved roadmap commitment.