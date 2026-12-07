# Skeleton Loading in Delta POS

This implementation is deliberately scoped to asynchronous content rather than
adding a global fake loading screen.

## Components

Use `Ui::SkeletonComponent.new(variant:, rows:, columns:)` to represent
an unpopulated asynchronous region. Available variants: `table`, `card`,
`dashboard`, `form`, `detail` and `list`. The component is decorative
(`aria-hidden`) and contains no focusable elements.

The CSS includes a subtle shimmer, dark-theme placeholders and a
`prefers-reduced-motion` fallback.

## Integration

`skeleton-loading` is a Stimulus controller on a stable wrapper around an
existing Turbo Frame. The wrapper supplies a content target, a hidden
placeholder target and optional localized status and error targets. It
listens for Turbo fetch/frame events and preserves existing rows during refresh.

For custom fetch clients, dispatch `skeleton:begin` and `skeleton:end`
on `document`, with matching `region` and `requestId` values. Only the
most recently started request can end the loading state.

The established asynchronous catalogs include suppliers, products,
categories, languages, branches, users, clients, units of measure and email templates. Supplier contact and
address pages also use card-shaped skeletons on cold pagination and preserve
previous records during filter requests. Document grids likewise show a card
skeleton only when filtering a currently empty results region.

Purchasing adds five directory frames (`admin_*_list`) covering requests,
quotations, orders, receipts and returns. Search, filters, metrics, sorting,
pagination, saved page size and clearing filters refresh the directory together
and advance browser history. The four contextual origin selectors use form
skeletons on genuine GET requests; detail links and document mutations target
`_top`. The admin Deltín loader covers mutations inside the purchasing loading
scope, not frame refreshes. Server-rendered related-document sections do not
introduce artificial loading.

## Shared administrative catalog contract

Use the layout partial `admin/shared/async_loading_frame` with a unique stable
`frame_id`, the appropriate skeleton variant and the canonical directory path.
The `catalog-frame` controller routes only same-origin, same-directory HTML
GET requests into that frame. Explicitly target filter and sort forms; do not
intercept downloads, mutation requests, nested modal frames or modified clicks.
Keep the region wrapper stable so that status, recovery and focus handling
survive a partial refresh. The browser URL must reflect applied filters.

Adopted in Promotions, Price lists, Taxes, Roles, the inventory overview and
branch inventory, Demo requests, Incidents, Accounts payable, Supplier
invoices, Supplier payments and Supplier credit notes. Existing catalogs keep
their specialized Turbo Stream, modal and live-search mechanisms; do not
replace a working specialized protocol merely to standardize markup.

Use the global Deltín loader for full-page navigation and non-GET business
operations within the administrative loading scope. Custom fetch mutations
(e.g. incident submission) dispatch `admin:action-loading` explicitly and
clear it on failure. Local refreshes must not activate the global overlay;
downloads and client-only interactions do not activate it. A delayed indicator
is not a confirmation of success. Keep help contextual and translated in
Spanish, English and Korean.

## When NOT to add one

Do not use a skeleton for immediately rendered server-side pages (including
the current dashboard), for synchronous forms, or for CRUD submissions.
Continue using button-level progress and the existing confirmed-action loader.
Do not introduce delays to make a skeleton visible.

## Testing

Component specs cover the six layouts, placeholders and parameter limits.
Browser feature specs cover preservation of existing results, an empty-region
placeholder, out-of-order requests and Turbo Frame targeting. Run the
project's regular asset build, RSpec, RuboCop, I18n and security checks.
