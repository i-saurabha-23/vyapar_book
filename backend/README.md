# Vyapar Book Backend

Node + TypeScript backend for generating quotation PDFs from Firestore data.

## Highlights
- Single unified quotation format template:
  - `formats/quotation-pdf.ts`
- Puppeteer PDF generation with Chromium fallback strategy:
  - Serverless: `@sparticuz/chromium + puppeteer-core`
  - Non-serverless/local: `puppeteer`
- A4 print baseline with standard 96 DPI viewport and page numbering.
- Section-level page break controls to avoid broken blocks across pages.

## Setup
```bash
cd backend
npm install
```

## Run Local API
```bash
npm run dev
```

Endpoint:
- `GET /quotation/:quotationId/pdf?uid=<requester_uid>`
- `POST /quotation/pdf` (render directly from JSON payload, no Firestore read)

Headers accepted:
- `x-user-uid` (alternative to query `uid`)

Payload endpoint body (`POST /quotation/pdf`) accepts:
- `quotation` object (or document fields at root)
- optional `issuer` object
- optional `party` object
- optional `items` array (if not in `quotation.items`)

## Build
```bash
npm run build
```

## Firebase Functions Entry
- `src/firebase-function.ts` exports `quotationPdf`

You can deploy this entry with your Firebase Functions setup.

## Notes
- Data source is Firestore (`quotations`, `users`, `customers`, `vendors`).
- If some legacy format fields are unavailable in your DB, they render as blank but structure stays intact.
