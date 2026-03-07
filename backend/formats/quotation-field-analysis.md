# Quotation Field Analysis

## 1. Fields Available In Current App Data

### Quotation (`quotations` collection)
- `id`
- `quotationNumber`
- `numberSequence`
- `financialYear`
- `createdBy`
- `createdByVyaparId`
- `party`:
  - `id`
  - `type` (`customer` / `vendor`)
  - `vyaparId`
  - `organizationName`
  - `ownerName`
  - `email`
  - `phone`
  - `gstNumber`
  - `gstState`
- `items[]`:
  - `title`
  - `description`
  - `hsnCode`
  - `quantity`
  - `unit`
  - `amount`
  - `discountType` (`rupees` / `percentage`)
  - `discountValue`
  - `gstPercent`
  - computed: `lineAmount`, `discountAmount`, `taxableAmount`, `gstAmount`, `totalAmount`
- `notes`
- `termsAndConditions`
- `quotationDate`
- `validTillDate`
- `validityDays`
- `subtotal`
- `discountTotal`
- `gstTotal`
- `grandTotal`
- `status` (`draft`, `sent`, `reverted`, `accepted`)
- `revision`
- response/sending metadata:
  - `recipientUid`
  - `recipientVyaparId`
  - `recipientMessage`
  - `sentAt`
  - `lastResponseAt`
  - `lastResponseMessage`
  - `acceptedAt`
  - `revertedAt`

### Issuer Profile (`users` collection)
- `organizationName`
- `ownerName`
- `vyaparId`
- `email`
- `phone`
- `documentPrefix`
- `gstState`
- `gstStateCode`
- `gstNumber`
- `bankName`
- `bankAccountNumber`
- `bankAccountHolderName`
- `bankIfscCode`
- `bankBranch`
- `companyLogoBase64`
- `companyLogoFileName`

### Party Master (`customers` / `vendors` collection, optional enrich)
- same banking/logo/GST/profile fields as party forms:
  - `organizationName`, `ownerName`, `email`, `phone`, `vyaparId`
  - `gstState`, `gstStateCode`, `gstNumber`
  - `bankName`, `bankAccountNumber`, `bankAccountHolderName`, `bankIfscCode`, `bankBranch`
  - `companyLogoBase64`, `companyLogoFileName`

## 2. Fields Present In Old Tally-Style Format But Not Always In Current Data
- PO number / reference number
- dispatch document number
- delivery date
- destination / transport details
- full postal address lines in structured form (`address_line1`, `address_line2`, `city`, `pincode`, `country`)

### Action
- Keep section structure the same.
- Leave unavailable fields blank (no fake data).
- Auto-fill if these fields start getting stored in Firestore in future.

## 3. Fields Present In Current Data But Missing/Underused In Old Format
- quotation `status`
- `revision`
- `financialYear`
- `validityDays`
- per-item discount information (`discountType`, `discountValue`, computed discount amount)
- both-party logos (issuer + selected party master)
- both-party bank details (issuer + selected party master)
- send metadata (`recipientVyaparId`, `recipientMessage`) when available

### Action
- Added these fields while preserving the existing document layout style.
- Added explicit **Discount** column in item table.
- Added structured metadata panel for status/revision/validity.

## 4. Layout/Print Standard Decisions
- Standard page: `A4`.
- Baseline CSS DPI: `96`.
- Puppeteer viewport locked to A4@96 DPI pixel dimensions for consistency.
- `preferCSSPageSize: true`.
- `@page` margins fixed.
- `break-inside: avoid` for key sections and item blocks.
- PDF footer includes `Page X of Y`.
