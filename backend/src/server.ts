import express from 'express';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import {
  buildQuotationPdfDataFromPayload,
  generateQuotationPdfBuffer,
  generateQuotationPdfFromFirestore,
  sanitizeFileName,
} from '../formats/quotation-pdf.js';

if (getApps().length === 0) {
  initializeApp();
}

const app = express();
app.use(express.json({ limit: '10mb' }));

app.use((req, res, next) => {
  const startedAt = Date.now();
  res.on('finish', () => {
    // eslint-disable-next-line no-console
    console.log(
      `[${new Date().toISOString()}] ${req.method} ${req.originalUrl} -> ${res.statusCode} (${Date.now() - startedAt}ms)`,
    );
  });
  next();
});

app.get('/health', (_req, res) => {
  res.status(200).json({
    ok: true,
    service: 'vyapar-book-backend',
    now: new Date().toISOString(),
  });
});

app.get('/quotation/:quotationId/pdf', async (req, res) => {
  try {
    const quotationId = String(req.params.quotationId ?? '').trim();
    const requesterUid = String(
      req.query.uid ?? req.header('x-user-uid') ?? '',
    ).trim();

    if (quotationId.length === 0) {
      res.status(400).json({ error: 'quotationId is required.' });
      return;
    }

    const pdfBuffer = await generateQuotationPdfFromFirestore({
      firestore: getFirestore(),
      quotationId,
      requesterUid: requesterUid || undefined,
    });
    const output = Buffer.isBuffer(pdfBuffer)
      ? pdfBuffer
      : Buffer.from(pdfBuffer);

    const fileName = sanitizeFileName(`quotation_${quotationId}`);
    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', `inline; filename="${fileName}.pdf"`);
    res.status(200).send(output);
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Unable to generate PDF.';
    const status = /not found|required|denied/i.test(message) ? 400 : 500;
    res.status(status).json({ error: message });
  }
});

app.post('/quotation/pdf', async (req, res) => {
  try {
    const document = buildQuotationPdfDataFromPayload(req.body);

    if (!document.quotationNumber.trim()) {
      res.status(400).json({ error: 'quotationNumber is required in payload.' });
      return;
    }

    const pdfBuffer = await generateQuotationPdfBuffer(document);
    const output = Buffer.isBuffer(pdfBuffer)
      ? pdfBuffer
      : Buffer.from(pdfBuffer);
    const fileName = sanitizeFileName(
      document.quotationNumber || `quotation_${document.quotationId || 'document'}`,
    );
    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', `inline; filename="${fileName}.pdf"`);
    res.status(200).send(output);
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Unable to generate PDF.';
    const status = /required|invalid|payload/i.test(message) ? 400 : 500;
    res.status(status).json({ error: message });
  }
});

const port = Number(process.env.PORT || 3000);
app.listen(port, '0.0.0.0', () => {
  // eslint-disable-next-line no-console
  console.log(`Vyapar backend listening on port ${port}`);
});
