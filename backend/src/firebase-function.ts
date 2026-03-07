import { onRequest } from 'firebase-functions/v2/https';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import {
  generateQuotationPdfFromFirestore,
  sanitizeFileName,
} from '../formats/quotation-pdf.js';

if (getApps().length === 0) {
  initializeApp();
}

const firestore = getFirestore();

export const quotationPdf = onRequest(
  { timeoutSeconds: 540, memory: '1GiB' },
  async (req, res) => {
    try {
      const quotationId = String(
        req.query.quotationId ?? req.query.id ?? '',
      ).trim();
      const requesterUid = String(
        req.query.uid ?? req.header('x-user-uid') ?? '',
      ).trim();

      if (quotationId.length === 0) {
        res.status(400).json({ error: 'quotationId is required.' });
        return;
      }

      const pdfBuffer = await generateQuotationPdfFromFirestore({
        firestore,
        quotationId,
        requesterUid: requesterUid || undefined,
      });

      const fileName = sanitizeFileName(`quotation_${quotationId}`);
      res.setHeader('Content-Type', 'application/pdf');
      res.setHeader('Content-Disposition', `inline; filename="${fileName}.pdf"`);
      res.status(200).send(pdfBuffer);
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Unable to generate PDF.';
      const status = /not found|required|denied/i.test(message) ? 400 : 500;
      res.status(status).json({ error: message });
    }
  },
);
