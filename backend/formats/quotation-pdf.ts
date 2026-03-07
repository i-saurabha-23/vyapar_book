import type { Firestore } from 'firebase-admin/firestore';
import { existsSync } from 'node:fs';
import { join } from 'node:path';

const RUPEE_SYMBOL = '\u20B9';
const NOTO_SANS_REGULAR_FONT_URL =
  'https://github.com/notofonts/noto-fonts/raw/main/hinted/ttf/NotoSans/NotoSans-Regular.ttf';
export const STANDARD_DPI = 96;
const A4_WIDTH_MM = 210;
const A4_HEIGHT_MM = 297;
const A4_WIDTH_PX = Math.round((A4_WIDTH_MM / 25.4) * STANDARD_DPI);
const A4_HEIGHT_PX = Math.round((A4_HEIGHT_MM / 25.4) * STANDARD_DPI);
const MIN_ITEM_ROWS = 0;

const COMMON_CHROMIUM_ARGS = [
  '--no-sandbox',
  '--disable-setuid-sandbox',
  '--disable-dev-shm-usage',
  '--disable-gpu',
  '--font-render-hinting=none',
  '--disable-web-security',
];

type JsonMap = Record<string, unknown>;

interface TaxSummaryRow {
  hsnCode: string;
  taxableAmount: number;
  cgstRate: number;
  cgstAmount: number;
  sgstRate: number;
  sgstAmount: number;
  igstRate: number;
  igstAmount: number;
  totalTaxAmount: number;
}

interface PuppeteerPage {
  setViewport(options: {
    width: number;
    height: number;
    deviceScaleFactor?: number;
  }): Promise<void>;
  setContent(
    html: string,
    options: { waitUntil: Array<'domcontentloaded' | 'networkidle0'> },
  ): Promise<void>;
  pdf(options: Record<string, unknown>): Promise<Buffer | Uint8Array>;
  close(): Promise<void>;
}

interface PuppeteerBrowser {
  newPage(): Promise<PuppeteerPage>;
  close(): Promise<void>;
}

interface PuppeteerLauncher {
  launch(options?: Record<string, unknown>): Promise<PuppeteerBrowser>;
}

interface BrowserEngine {
  launcher: PuppeteerLauncher;
  launchOptions: Record<string, unknown>;
}

export interface PdfPartyProfile {
  name: string;
  vyaparId: string;
  ownerName: string;
  email: string;
  phone: string;
  gstNumber: string;
  gstState: string;
  gstStateCode: string;
  bankName: string;
  bankAccountNumber: string;
  bankAccountHolderName: string;
  bankIfscCode: string;
  bankBranch: string;
  logoDataUri?: string;
  addressLine1: string;
  addressLine2: string;
  city: string;
  pincode: string;
  country: string;
}

export interface PdfQuotationItem {
  serialNumber: number;
  title: string;
  description: string;
  hsnCode: string;
  quantity: number;
  unit: string;
  rate: number;
  discountType: 'rupees' | 'percentage';
  discountValue: number;
  discountAmount: number;
  gstPercent: number;
  gstAmount: number;
  taxableAmount: number;
  lineTotal: number;
}

export interface PdfQuotationDocument {
  quotationId: string;
  quotationNumber: string;
  statusLabel: string;
  revision: number;
  financialYear: string;
  quotationDate: Date;
  validTillDate: Date;
  validityDays: number;
  createdByVyaparId: string;
  recipientVyaparId: string;
  recipientMessage: string;
  notes: string;
  termsAndConditions: string;
  subtotal: number;
  discountTotal: number;
  gstTotal: number;
  grandTotal: number;
  items: PdfQuotationItem[];
  issuer: PdfPartyProfile;
  party: PdfPartyProfile;
  isIntraStateTax: boolean;
  generatedAt: Date;
}

export interface BuildQuotationPdfDataInput {
  firestore: Firestore;
  quotationId: string;
  requesterUid?: string;
}

export interface GeneratePdfOptions {
  preferServerlessChromium?: boolean;
}

function resolveDefaultExport<T>(module: { default?: T } | T): T {
  return (module as { default?: T }).default ?? (module as T);
}

function asRecord(value: unknown): JsonMap {
  if (typeof value === 'object' && value !== null) {
    return value as JsonMap;
  }
  return {};
}

function asString(value: unknown): string {
  if (typeof value === 'string') return value.trim();
  if (typeof value === 'number' && Number.isFinite(value)) return String(value);
  if (typeof value === 'boolean') return value ? 'true' : 'false';
  return '';
}

function isNumericValue(value: unknown): boolean {
  if (typeof value === 'number') return Number.isFinite(value);
  if (typeof value === 'string') {
    const text = value.trim();
    return text.length > 0 && !Number.isNaN(Number(text));
  }
  return false;
}

function asNumber(value: unknown): number {
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  if (typeof value === 'string' && value.trim().length > 0) {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  return 0;
}

function asDate(value: unknown): Date | null {
  if (value instanceof Date) return value;
  if (typeof value === 'number' && Number.isFinite(value)) {
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? null : date;
  }
  if (typeof value === 'string' && value.trim().length > 0) {
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? null : date;
  }
  if (typeof value === 'object' && value !== null) {
    const maybeTimestamp = value as { toDate?: () => Date };
    if (typeof maybeTimestamp.toDate === 'function') {
      const date = maybeTimestamp.toDate();
      return date instanceof Date ? date : null;
    }
  }
  return null;
}

function asBoolean(value: unknown): boolean | null {
  if (typeof value === 'boolean') return value;
  if (typeof value === 'number') {
    if (value === 1) return true;
    if (value === 0) return false;
  }
  if (typeof value === 'string') {
    const normalized = value.trim().toLowerCase();
    if (normalized === 'true' || normalized === '1') return true;
    if (normalized === 'false' || normalized === '0') return false;
  }
  return null;
}

function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}

function hasUsableExecutablePath(path: string): boolean {
  const normalized = asString(path);
  if (normalized.length === 0) return false;
  return existsSync(normalized);
}

function configureVercelChromiumRuntime(): void {
  if (process.platform !== 'linux') return;

  const vercelFlag = asString(process.env.VERCEL).toLowerCase();
  const isVercelRuntime = vercelFlag === '1' || vercelFlag === 'true';
  if (!isVercelRuntime) return;

  // Older @sparticuz/chromium versions only initialize AL2023 libs when an AWS runtime hint exists.
  if (
    asString(process.env.AWS_EXECUTION_ENV).length === 0 &&
    asString(process.env.AWS_LAMBDA_JS_RUNTIME).length === 0
  ) {
    process.env.AWS_LAMBDA_JS_RUNTIME = 'nodejs20.x';
  }

  if (asString(process.env.FONTCONFIG_PATH).length === 0) {
    process.env.FONTCONFIG_PATH = '/tmp/fonts';
  }

  const libraryRoot = '/tmp/al2023/lib';
  const existingLibraryPath = asString(process.env.LD_LIBRARY_PATH);
  if (existingLibraryPath.length === 0) {
    process.env.LD_LIBRARY_PATH = libraryRoot;
    return;
  }

  const parts = existingLibraryPath
    .split(':')
    .map((value) => value.trim())
    .filter((value) => value.length > 0);
  if (!parts.includes(libraryRoot)) {
    process.env.LD_LIBRARY_PATH = [libraryRoot, ...parts].join(':');
  }
}

async function preloadChromiumUnicodeFonts(chromium: {
  font?: (input: string) => Promise<string>;
}): Promise<void> {
  if (typeof chromium.font !== 'function') return;

  const localFontCandidates = [
    join(process.cwd(), 'assets', 'fonts', 'NotoSans-Regular.ttf'),
    join(process.cwd(), 'backend', 'assets', 'fonts', 'NotoSans-Regular.ttf'),
    join(process.cwd(), 'dist', 'assets', 'fonts', 'NotoSans-Regular.ttf'),
  ];

  for (const candidate of localFontCandidates) {
    if (!existsSync(candidate)) continue;
    try {
      await chromium.font(candidate);
      return;
    } catch (_) {
      // try the next candidate
    }
  }

  try {
    await chromium.font(NOTO_SANS_REGULAR_FONT_URL);
  } catch (_) {
    // Font preload is best-effort only.
  }
}

function resolveLocalBrowserExecutablePath(): string {
  const candidates: string[] = [];

  const envCandidates = [
    process.env.CHROME_EXECUTABLE_PATH,
    process.env.PUPPETEER_EXECUTABLE_PATH,
    process.env.EDGE_EXECUTABLE_PATH,
  ];
  for (const value of envCandidates) {
    const normalized = asString(value);
    if (normalized.length > 0) candidates.push(normalized);
  }

  if (process.platform === 'win32') {
    const programFiles = asString(process.env.PROGRAMFILES);
    const programFilesX86 = asString(process.env['PROGRAMFILES(X86)']);
    const localAppData = asString(process.env.LOCALAPPDATA);

    const windowsCandidates = [
      ...(programFiles.length > 0
        ? [
            join(programFiles, 'Google', 'Chrome', 'Application', 'chrome.exe'),
            join(programFiles, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
          ]
        : []),
      ...(programFilesX86.length > 0
        ? [
            join(
              programFilesX86,
              'Google',
              'Chrome',
              'Application',
              'chrome.exe',
            ),
            join(
              programFilesX86,
              'Microsoft',
              'Edge',
              'Application',
              'msedge.exe',
            ),
          ]
        : []),
      ...(localAppData.length > 0
        ? [
            join(localAppData, 'Google', 'Chrome', 'Application', 'chrome.exe'),
            join(localAppData, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
          ]
        : []),
    ];

    for (const value of windowsCandidates) {
      const normalized = asString(value);
      if (normalized.length > 0) candidates.push(normalized);
    }
  }

  for (const candidate of candidates) {
    if (hasUsableExecutablePath(candidate)) {
      return candidate;
    }
  }

  return '';
}

function escapeHtml(value: string): string {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

function preserveMultilineText(value: string): string {
  return escapeHtml(value)
      .replaceAll('\t', '&nbsp;&nbsp;&nbsp;&nbsp;')
      .replaceAll('\r\n', '\n')
      .replaceAll('\n', '<br>');
}

function firstNonEmptyString(sources: JsonMap[], keys: string[]): string {
  for (const source of sources) {
    for (const key of keys) {
      const candidate = asString(source[key]);
      if (candidate.length > 0) return candidate;
    }
  }
  return '';
}

function formatIndianDate(date: Date): string {
  const day = String(date.getDate()).padStart(2, '0');
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const year = String(date.getFullYear());
  return `${day}/${month}/${year}`;
}

function formatIndianAmount(amount: number): string {
  const absolute = Math.abs(amount);
  const formatter = new Intl.NumberFormat('en-IN', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
  const formatted = formatter.format(absolute);
  return amount < 0 ? `-${formatted}` : formatted;
}

function formatQuantity(quantity: number): string {
  if (Number.isInteger(quantity)) return String(quantity);
  return quantity.toFixed(2);
}

function deriveStateCodeFromGst(gstNumber: string): string {
  const normalized = gstNumber.trim().toUpperCase();
  if (normalized.length < 2) return '';
  const code = normalized.slice(0, 2);
  return /^[0-9]{2}$/.test(code) ? code : '';
}

function inferLogoDataUri(base64Raw: string, fileNameRaw: string): string | undefined {
  const base64 = base64Raw.trim();
  if (!base64) return undefined;
  if (base64.startsWith('data:image/')) return base64;

  const fileName = fileNameRaw.trim().toLowerCase();
  let mimeType = 'image/png';
  if (fileName.endsWith('.jpg') || fileName.endsWith('.jpeg')) {
    mimeType = 'image/jpeg';
  } else if (fileName.endsWith('.webp')) {
    mimeType = 'image/webp';
  } else if (fileName.endsWith('.svg')) {
    mimeType = 'image/svg+xml';
  } else if (fileName.endsWith('.gif')) {
    mimeType = 'image/gif';
  }

  return `data:${mimeType};base64,${base64.replaceAll('\n', '')}`;
}

function quotationStatusLabel(rawStatus: string): string {
  switch (rawStatus.trim().toLowerCase()) {
    case 'sent':
      return 'Sent';
    case 'reverted':
      return 'Reverted';
    case 'accepted':
      return 'Accepted';
    case 'draft':
    default:
      return 'Draft';
  }
}

function twoDigitWords(value: number): string {
  const units = [
    'Zero',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];

  const tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  if (value < 20) return units[value];
  const tenPart = Math.floor(value / 10);
  const unitPart = value % 10;
  return unitPart === 0 ? tens[tenPart] : `${tens[tenPart]} ${units[unitPart]}`;
}

function threeDigitWords(value: number): string {
  const hundreds = Math.floor(value / 100);
  const remainder = value % 100;
  if (hundreds === 0) return twoDigitWords(remainder);
  if (remainder === 0) return `${twoDigitWords(hundreds)} Hundred`;
  return `${twoDigitWords(hundreds)} Hundred ${twoDigitWords(remainder)}`;
}

function numberToIndianWords(value: number): string {
  if (value === 0) return 'Zero';

  const parts: string[] = [];
  const crore = Math.floor(value / 10000000);
  const lakh = Math.floor((value % 10000000) / 100000);
  const thousand = Math.floor((value % 100000) / 1000);
  const hundredAndBelow = value % 1000;

  if (crore > 0) parts.push(`${numberToIndianWords(crore)} Crore`);
  if (lakh > 0) parts.push(`${numberToIndianWords(lakh)} Lakh`);
  if (thousand > 0) parts.push(`${numberToIndianWords(thousand)} Thousand`);
  if (hundredAndBelow > 0) parts.push(threeDigitWords(hundredAndBelow));

  return parts.join(' ');
}

function amountToWordsInr(amount: number): string {
  const absolute = Math.abs(amount);
  const rupees = Math.floor(absolute);
  const paise = Math.round((absolute - rupees) * 100);

  let words = `${numberToIndianWords(rupees)} Rupees`;
  if (paise > 0) {
    words += ` and ${numberToIndianWords(paise)} Paise`;
  }
  words += ' Only';
  return amount < 0 ? `Minus ${words}` : words;
}

function computeTaxSummaryRows(
  items: PdfQuotationItem[],
  isIntraState: boolean,
): TaxSummaryRow[] {
  const breakdown = new Map<string, TaxSummaryRow>();

  for (const item of items) {
    const hsnCode = item.hsnCode || 'N/A';
    const rate = clamp(item.gstPercent, 0, 100);
    const key = `${hsnCode}|${rate.toFixed(2)}`;
    const existing = breakdown.get(key);

    const cgstRate = isIntraState ? rate / 2 : 0;
    const sgstRate = isIntraState ? rate / 2 : 0;
    const igstRate = isIntraState ? 0 : rate;
    const cgstAmount = isIntraState ? item.gstAmount / 2 : 0;
    const sgstAmount = isIntraState ? item.gstAmount / 2 : 0;
    const igstAmount = isIntraState ? 0 : item.gstAmount;

    if (existing == null) {
      breakdown.set(key, {
        hsnCode,
        taxableAmount: item.taxableAmount,
        cgstRate,
        cgstAmount,
        sgstRate,
        sgstAmount,
        igstRate,
        igstAmount,
        totalTaxAmount: item.gstAmount,
      });
      continue;
    }

    existing.taxableAmount += item.taxableAmount;
    existing.cgstAmount += cgstAmount;
    existing.sgstAmount += sgstAmount;
    existing.igstAmount += igstAmount;
    existing.totalTaxAmount += item.gstAmount;
  }

  return Array.from(breakdown.values());
}

function mapPdfPartyProfile(primary: JsonMap, fallback: JsonMap): PdfPartyProfile {
  const sources = [primary, fallback];
  const logoBase64 = firstNonEmptyString(sources, ['companyLogoBase64', 'company_logo']);
  const logoFileName = firstNonEmptyString(sources, ['companyLogoFileName', 'company_logo_file']);
  const gstNumber = firstNonEmptyString(sources, ['gstNumber', 'gst_number', 'gstin']);
  const explicitStateCode = firstNonEmptyString(sources, ['gstStateCode', 'gst_state_code']);

  return {
    name: firstNonEmptyString(sources, [
      'organizationName',
      'company_name',
      'companyName',
    ]),
    vyaparId: firstNonEmptyString(sources, ['vyaparId', 'vyapar_id']),
    ownerName: firstNonEmptyString(sources, ['ownerName', 'owner_name', 'contact_person']),
    email: firstNonEmptyString(sources, ['email', 'company_email']),
    phone: firstNonEmptyString(sources, ['phone', 'mobile', 'company_phone']),
    gstNumber,
    gstState: firstNonEmptyString(sources, ['gstState', 'gst_state', 'state']),
    gstStateCode: explicitStateCode || deriveStateCodeFromGst(gstNumber),
    bankName: firstNonEmptyString(sources, ['bankName', 'bank_name']),
    bankAccountNumber: firstNonEmptyString(sources, [
      'bankAccountNumber',
      'bank_account_number',
    ]),
    bankAccountHolderName: firstNonEmptyString(sources, [
      'bankAccountHolderName',
      'bank_account_holder_name',
      'account_holder_name',
    ]),
    bankIfscCode: firstNonEmptyString(sources, ['bankIfscCode', 'bank_ifsc', 'ifsc']),
    bankBranch: firstNonEmptyString(sources, ['bankBranch', 'bank_branch']),
    logoDataUri: inferLogoDataUri(logoBase64, logoFileName),
    addressLine1: firstNonEmptyString(sources, ['addressLine1', 'address_line1']),
    addressLine2: firstNonEmptyString(sources, ['addressLine2', 'address_line2']),
    city: firstNonEmptyString(sources, ['city']),
    pincode: firstNonEmptyString(sources, ['pincode', 'postalCode']),
    country: firstNonEmptyString(sources, ['country']),
  };
}

async function loadPartyMasterRecord(
  firestore: Firestore,
  partyType: string,
  partyId: string,
): Promise<JsonMap> {
  if (!partyId) return {};
  const collection = partyType.trim().toLowerCase() === 'vendor' ? 'vendors' : 'customers';
  const doc = await firestore.collection(collection).doc(partyId).get();
  return asRecord(doc.data());
}

export async function buildQuotationPdfDataFromFirestore(
  input: BuildQuotationPdfDataInput,
): Promise<PdfQuotationDocument> {
  const quotationId = input.quotationId.trim();
  if (!quotationId) {
    throw new Error('Quotation id is required.');
  }

  const quotationDoc = await input.firestore.collection('quotations').doc(quotationId).get();
  if (!quotationDoc.exists) {
    throw new Error('Quotation not found.');
  }

  const quotation = asRecord(quotationDoc.data());
  const createdBy = asString(quotation.createdBy);
  const recipientUid = asString(quotation.recipientUid);
  const requesterUid = asString(input.requesterUid);

  if (requesterUid && requesterUid !== createdBy && requesterUid !== recipientUid) {
    throw new Error('Access denied for this quotation.');
  }

  if (!createdBy) {
    throw new Error('Quotation has no issuer reference.');
  }

  const issuerDoc = await input.firestore.collection('users').doc(createdBy).get();
  const issuerRecord = asRecord(issuerDoc.data());
  const quotationParty = asRecord(quotation.party);
  const partyType = asString(quotationParty.type);
  const partyId = asString(quotationParty.id);
  const partyMasterRecord = await loadPartyMasterRecord(input.firestore, partyType, partyId);

  const issuer = mapPdfPartyProfile(issuerRecord, {});
  const party = mapPdfPartyProfile(quotationParty, partyMasterRecord);

  const rawItems = Array.isArray(quotation.items) ? quotation.items : [];
  const mappedItems: PdfQuotationItem[] = rawItems.map((value, index) => {
    const item = asRecord(value);
    const quantity = clamp(asNumber(item.quantity), 0, Number.MAX_SAFE_INTEGER);
    const rate = clamp(asNumber(item.amount), 0, Number.MAX_SAFE_INTEGER);
    const discountTypeRaw = asString(item.discountType).toLowerCase();
    const discountType: 'rupees' | 'percentage' =
      discountTypeRaw === 'percentage' ? 'percentage' : 'rupees';
    const discountValue = clamp(asNumber(item.discountValue), 0, Number.MAX_SAFE_INTEGER);
    const lineAmount = quantity * rate;
    const discountAmount =
      discountType === 'rupees'
        ? clamp(discountValue, 0, lineAmount)
        : lineAmount * (clamp(discountValue, 0, 100) / 100);
    const taxableAmount = Math.max(0, lineAmount - discountAmount);
    const gstPercent = clamp(asNumber(item.gstPercent), 0, 100);
    const gstAmount = taxableAmount * (gstPercent / 100);
    const lineTotal = taxableAmount + gstAmount;

    return {
      serialNumber: index + 1,
      title: asString(item.title),
      description: asString(item.description),
      hsnCode: asString(item.hsnCode),
      quantity,
      unit: asString(item.unit) || 'Nos',
      rate,
      discountType,
      discountValue,
      discountAmount,
      gstPercent,
      gstAmount,
      taxableAmount,
      lineTotal,
    };
  });

  const computedSubtotal = mappedItems.reduce((sum, item) => sum + item.quantity * item.rate, 0);
  const computedDiscount = mappedItems.reduce((sum, item) => sum + item.discountAmount, 0);
  const computedGst = mappedItems.reduce((sum, item) => sum + item.gstAmount, 0);
  const computedGrandTotal = mappedItems.reduce((sum, item) => sum + item.lineTotal, 0);

  const subtotal = isNumericValue(quotation.subtotal)
    ? asNumber(quotation.subtotal)
    : computedSubtotal;
  const discountTotal = isNumericValue(quotation.discountTotal)
    ? asNumber(quotation.discountTotal)
    : computedDiscount;
  const gstTotal = isNumericValue(quotation.gstTotal)
    ? asNumber(quotation.gstTotal)
    : computedGst;
  const grandTotal = isNumericValue(quotation.grandTotal)
    ? asNumber(quotation.grandTotal)
    : computedGrandTotal;

  const quotationDate = asDate(quotation.quotationDate) ?? new Date();
  const validTillDate = asDate(quotation.validTillDate) ?? quotationDate;
  const inferredValidityDays = Math.max(
    1,
    Math.floor(
      (validTillDate.getTime() - quotationDate.getTime()) / (1000 * 60 * 60 * 24),
    ) + 1,
  );
  const validityDaysFromDb = asNumber(quotation.validityDays);
  const validityDays = validityDaysFromDb > 0
    ? Math.round(validityDaysFromDb)
    : inferredValidityDays;

  const issuerStateCode = issuer.gstStateCode || deriveStateCodeFromGst(issuer.gstNumber);
  const partyStateCode = party.gstStateCode || deriveStateCodeFromGst(party.gstNumber);
  const isIntraStateTax =
    issuerStateCode.length === 0 || partyStateCode.length === 0
      ? true
      : issuerStateCode === partyStateCode;

  return {
    quotationId,
    quotationNumber: asString(quotation.quotationNumber),
    statusLabel: quotationStatusLabel(asString(quotation.status)),
    revision: Math.max(1, Math.round(asNumber(quotation.revision) || 1)),
    financialYear: asString(quotation.financialYear),
    quotationDate,
    validTillDate,
    validityDays,
    createdByVyaparId: asString(quotation.createdByVyaparId),
    recipientVyaparId: asString(quotation.recipientVyaparId),
    recipientMessage: asString(quotation.recipientMessage),
    notes: asString(quotation.notes),
    termsAndConditions: asString(quotation.termsAndConditions),
    subtotal,
    discountTotal,
    gstTotal,
    grandTotal,
    items: mappedItems,
    issuer,
    party,
    isIntraStateTax,
    generatedAt: new Date(),
  };
}

function inferFinancialYear(value: string, quotationDate: Date): string {
  if (value.trim().length > 0) return value.trim();
  const year = quotationDate.getFullYear();
  const month = quotationDate.getMonth() + 1;
  const startYear = month >= 4 ? year : year - 1;
  const endYear = (startYear + 1).toString().slice(-2);
  return `${startYear}-${endYear}`;
}

export function buildQuotationPdfDataFromPayload(payload: unknown): PdfQuotationDocument {
  const root = asRecord(payload);
  const quotationFromRoot = asRecord(root.quotation);
  const quotation = Object.keys(quotationFromRoot).length > 0 ? quotationFromRoot : root;

  const issuerFromRoot = asRecord(root.issuer);
  const issuerFromQuotation = asRecord(quotation.issuer);
  const issuerSource = Object.keys(issuerFromRoot).length > 0
    ? issuerFromRoot
    : issuerFromQuotation;

  const partyFromRoot = asRecord(root.party);
  const partyFromQuotation = asRecord(quotation.party);
  const partySource = Object.keys(partyFromQuotation).length > 0
    ? partyFromQuotation
    : partyFromRoot;

  const issuer = mapPdfPartyProfile(issuerSource, {});
  const party = mapPdfPartyProfile(partySource, {});

  const rawItems = Array.isArray(quotation.items)
    ? quotation.items
    : Array.isArray(root.items)
      ? root.items
      : [];

  const mappedItems: PdfQuotationItem[] = rawItems.map((value, index) => {
    const item = asRecord(value);
    const quantity = clamp(asNumber(item.quantity), 0, Number.MAX_SAFE_INTEGER);
    const rate = clamp(asNumber(item.amount ?? item.rate), 0, Number.MAX_SAFE_INTEGER);

    const discountTypeRaw = asString(item.discountType).toLowerCase();
    const discountType: 'rupees' | 'percentage' =
      discountTypeRaw === 'percentage' ? 'percentage' : 'rupees';
    const discountValue = clamp(asNumber(item.discountValue), 0, Number.MAX_SAFE_INTEGER);

    const lineAmount = quantity * rate;
    const discountAmount =
      discountType === 'rupees'
        ? clamp(discountValue, 0, lineAmount)
        : lineAmount * (clamp(discountValue, 0, 100) / 100);
    const taxableAmount = Math.max(0, lineAmount - discountAmount);
    const gstPercent = clamp(asNumber(item.gstPercent), 0, 100);
    const gstAmount = taxableAmount * (gstPercent / 100);
    const lineTotal = taxableAmount + gstAmount;

    return {
      serialNumber: index + 1,
      title: asString(item.title),
      description: asString(item.description),
      hsnCode: asString(item.hsnCode),
      quantity,
      unit: asString(item.unit) || 'Nos',
      rate,
      discountType,
      discountValue,
      discountAmount,
      gstPercent,
      gstAmount,
      taxableAmount,
      lineTotal,
    };
  });

  const computedSubtotal = mappedItems.reduce((sum, item) => sum + item.quantity * item.rate, 0);
  const computedDiscount = mappedItems.reduce((sum, item) => sum + item.discountAmount, 0);
  const computedGst = mappedItems.reduce((sum, item) => sum + item.gstAmount, 0);
  const computedGrandTotal = mappedItems.reduce((sum, item) => sum + item.lineTotal, 0);

  const subtotal = isNumericValue(quotation.subtotal)
    ? asNumber(quotation.subtotal)
    : computedSubtotal;
  const discountTotal = isNumericValue(quotation.discountTotal)
    ? asNumber(quotation.discountTotal)
    : computedDiscount;
  const gstTotal = isNumericValue(quotation.gstTotal)
    ? asNumber(quotation.gstTotal)
    : computedGst;
  const grandTotal = isNumericValue(quotation.grandTotal)
    ? asNumber(quotation.grandTotal)
    : computedGrandTotal;

  const quotationDate = asDate(quotation.quotationDate) ?? new Date();
  const validTillDate = asDate(quotation.validTillDate) ?? quotationDate;
  const inferredValidityDays = Math.max(
    1,
    Math.floor(
      (validTillDate.getTime() - quotationDate.getTime()) / (1000 * 60 * 60 * 24),
    ) + 1,
  );
  const validityDaysFromPayload = asNumber(quotation.validityDays);
  const validityDays = validityDaysFromPayload > 0
    ? Math.round(validityDaysFromPayload)
    : inferredValidityDays;

  const explicitIntraStateTax = asBoolean(
    root.isIntraStateTax ?? quotation.isIntraStateTax,
  );
  const issuerStateCode = issuer.gstStateCode || deriveStateCodeFromGst(issuer.gstNumber);
  const partyStateCode = party.gstStateCode || deriveStateCodeFromGst(party.gstNumber);
  const derivedIntraStateTax =
    issuerStateCode.length === 0 || partyStateCode.length === 0
      ? true
      : issuerStateCode === partyStateCode;
  const isIntraStateTax = explicitIntraStateTax ?? derivedIntraStateTax;

  const statusLabelCandidate = asString(quotation.statusLabel);
  const statusLabel = statusLabelCandidate.length > 0
    ? statusLabelCandidate
    : quotationStatusLabel(asString(quotation.status));

  return {
    quotationId: asString(quotation.quotationId || quotation.id || root.quotationId),
    quotationNumber: asString(quotation.quotationNumber),
    statusLabel,
    revision: Math.max(1, Math.round(asNumber(quotation.revision) || 1)),
    financialYear: inferFinancialYear(asString(quotation.financialYear), quotationDate),
    quotationDate,
    validTillDate,
    validityDays,
    createdByVyaparId: asString(quotation.createdByVyaparId),
    recipientVyaparId: asString(quotation.recipientVyaparId),
    recipientMessage: asString(quotation.recipientMessage),
    notes: asString(quotation.notes),
    termsAndConditions: asString(quotation.termsAndConditions),
    subtotal,
    discountTotal,
    gstTotal,
    grandTotal,
    items: mappedItems,
    issuer,
    party,
    isIntraStateTax,
    generatedAt: new Date(),
  };
}

function labeledValue(label: string, value: string): string {
  const normalized = value.trim();
  return `${label}: ${normalized.length === 0 ? '-' : escapeHtml(normalized)}`;
}

function buildAddressBlock(profile: PdfPartyProfile): string {
  const lines = [
    profile.addressLine1,
    profile.addressLine2,
    [profile.city, profile.pincode]
      .filter((value) => value.trim().length > 0)
      .join(' - '),
    profile.country,
  ].filter((value) => value.trim().length > 0);
  return lines.length === 0 ? '-' : lines.map((line) => escapeHtml(line)).join('<br>');
}

function itemDescription(item: PdfQuotationItem): string {
  const title = escapeHtml(item.title || '-');
  const description = item.description.trim();
  if (description.length === 0) {
    return `<div class="item-entry-title">${title}</div>`;
  }
  return `
    <div class="item-entry-title">${title}</div>
    <div class="item-entry-description">${preserveMultilineText(description)}</div>
  `.trim();
}

function itemDiscountText(item: PdfQuotationItem): string {
  if (item.discountType === 'percentage') {
    return `${formatIndianAmount(item.discountValue)}%`;
  }
  return `${RUPEE_SYMBOL} ${formatIndianAmount(item.discountValue)}`;
}

function buildTaxTableHtml(document: PdfQuotationDocument): string {
  if (document.gstTotal <= 0) return '';

  const summaryRows = computeTaxSummaryRows(document.items, document.isIntraStateTax);

  return `
    <div class="tax-table-wrap no-break">
      <table class="tax-table">
        <thead>
          <tr>
            <th rowspan="2">HSN/SAC</th>
            <th rowspan="2">Taxable Value</th>
            ${
              document.isIntraStateTax
                ? '<th colspan="2">Central Tax</th><th colspan="2">State Tax</th>'
                : '<th colspan="2">Integrated Tax</th>'
            }
            <th rowspan="2">Total Tax Amount</th>
          </tr>
          <tr>
            <th>Rate</th>
            <th>Amount</th>
            ${document.isIntraStateTax ? '<th>Rate</th><th>Amount</th>' : ''}
          </tr>
        </thead>
        <tbody>
          ${summaryRows.map((row) => `
            <tr>
              <td>${escapeHtml(row.hsnCode)}</td>
              <td class="text-right">${formatIndianAmount(row.taxableAmount)}</td>
              ${
                document.isIntraStateTax
                  ? `
              <td>${formatIndianAmount(row.cgstRate)}%</td>
              <td class="text-right">${formatIndianAmount(row.cgstAmount)}</td>
              <td>${formatIndianAmount(row.sgstRate)}%</td>
              <td class="text-right">${formatIndianAmount(row.sgstAmount)}</td>
                  `
                  : `
              <td>${formatIndianAmount(row.igstRate)}%</td>
              <td class="text-right">${formatIndianAmount(row.igstAmount)}</td>
                  `
              }
              <td class="text-right">${formatIndianAmount(row.totalTaxAmount)}</td>
            </tr>
          `).join('')}
          <tr class="strong-row">
            <td>Total</td>
            <td class="text-right">${formatIndianAmount(document.subtotal - document.discountTotal)}</td>
            ${
              document.isIntraStateTax
                ? `
            <td></td>
            <td class="text-right">${formatIndianAmount(document.gstTotal / 2)}</td>
            <td></td>
            <td class="text-right">${formatIndianAmount(document.gstTotal / 2)}</td>
                `
                : `
            <td></td>
            <td class="text-right">${formatIndianAmount(document.gstTotal)}</td>
                `
            }
            <td class="text-right">${formatIndianAmount(document.gstTotal)}</td>
          </tr>
        </tbody>
      </table>
      <div class="tax-words"><strong>Tax Amount (in words):</strong> ${escapeHtml(
        amountToWordsInr(document.gstTotal),
      )}</div>
    </div>
  `;
}

export function buildQuotationHtml(document: PdfQuotationDocument): string {
  const totalQuantity = document.items.reduce((sum, item) => sum + item.quantity, 0);
  const fillerRowsCount = Math.max(0, MIN_ITEM_ROWS - document.items.length);
  const hasItemRows = document.items.length + fillerRowsCount > 0;
  const hasTaxBreakdown = document.gstTotal > 0;
  const issuedByName = document.issuer.name || 'Issuer';
  const partyName = document.party.name || 'Party';

  const notesHtml = document.notes.trim().length === 0
    ? '-'
    : preserveMultilineText(document.notes);
  const termsHtml = document.termsAndConditions.trim().length === 0
    ? '-'
    : preserveMultilineText(document.termsAndConditions);

  return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Quotation - ${escapeHtml(document.quotationNumber)}</title>
  <style>
    @page {
      size: A4;
      margin: 10mm;
    }

    * { box-sizing: border-box; }
    html, body { margin: 0; padding: 0; }
    body {
      font-family: 'Noto Sans', 'DejaVu Sans', 'Arial Unicode MS', Arial, Helvetica, sans-serif;
      font-size: 10px;
      line-height: 1.3;
      color: #111827;
      background: #ffffff;
      width: 100%;
    }

    .invoice-page {
      width: 100%;
      max-width: 210mm;
      margin: 0 auto;
    }

    .no-break {
      break-inside: avoid;
      page-break-inside: avoid;
    }

    .title {
      text-align: center;
      font-size: 14px;
      font-weight: bold;
      padding: 6px 0;
      border: 1px solid #000;
      border-bottom: none;
      letter-spacing: 0.4px;
    }

    .main-box {
      border: 1px solid #000;
      border-bottom: none;
    }

    .main-row {
      display: flex;
      align-items: stretch;
    }

    .left-col {
      width: 50%;
      border-right: 1px solid #000;
    }

    .right-col {
      width: 50%;
    }

    .company-header {
      display: flex;
      border-bottom: 1px solid #000;
      min-height: 84px;
    }

    .logo-box {
      width: 70px;
      border-right: 1px solid #000;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 4px;
      background: #fff;
    }

    .logo-box img {
      max-width: 100%;
      max-height: 72px;
      object-fit: contain;
    }

    .logo-placeholder {
      width: 100%;
      height: 68px;
      border: 1px dashed #9ca3af;
      display: flex;
      align-items: center;
      justify-content: center;
      color: #9ca3af;
      font-size: 8px;
      text-align: center;
      padding: 2px;
    }

    .company-info {
      flex: 1;
      padding: 4px 6px;
      font-size: 9px;
      line-height: 1.28;
    }

    .company-name {
      font-size: 11px;
      font-weight: bold;
      margin-bottom: 2px;
    }

    .party-section {
      padding: 4px 6px;
      border-bottom: 1px solid #000;
    }

    .party-section:last-child {
      border-bottom: none;
    }

    .party-header {
      display: flex;
      justify-content: space-between;
      gap: 6px;
      margin-bottom: 1px;
    }

    .party-label {
      font-size: 10px;
      font-weight: 600;
    }

    .party-logo {
      width: 48px;
      height: 30px;
      border: 1px solid #d1d5db;
      display: flex;
      align-items: center;
      justify-content: center;
      background: #fff;
      overflow: hidden;
      flex-shrink: 0;
    }

    .party-logo img {
      width: 100%;
      height: 100%;
      object-fit: contain;
    }

    .party-name {
      font-size: 11px;
      font-weight: bold;
      margin-bottom: 1px;
    }

    .party-details {
      font-size: 9px;
      line-height: 1.25;
    }

    .detail-row {
      display: flex;
      border-bottom: 1px solid #000;
      min-height: 16px;
    }

    .detail-row:last-child { border-bottom: none; }

    .detail-cell {
      border-right: 1px solid #000;
      display: flex;
      align-items: center;
      padding: 1px 4px;
      font-size: 9px;
      min-height: 16px;
    }

    .detail-cell:last-child { border-right: none; }

    .w25 { width: 25%; }
    .w30 { width: 30%; }
    .w50 { width: 50%; }
    .w70 { width: 70%; }
    .w100 { width: 100%; }

    .detail-value-nowrap {
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .items-section {
      border: 1px solid #000;
      border-bottom: none;
    }

    .items-header {
      display: flex;
      border-bottom: 1px solid #000;
      background: #fff;
    }

    .items-header > div {
      border-right: 1px solid #000;
      padding: 3px 2px;
      font-size: 9px;
      font-weight: bold;
      text-align: center;
    }

    .items-header > div:last-child { border-right: none; }

    .items-body {
      min-height: 0;
    }

    .item-row {
      display: flex;
      min-height: 20px;
      break-inside: avoid;
      page-break-inside: avoid;
    }

    .item-row > div {
      border-right: 1px solid #000;
      border-bottom: none;
      padding: 2px 3px;
      font-size: 9px;
      display: flex;
      align-items: center;
    }

    .item-row > div:last-child { border-right: none; }
    .item-row + .item-row > div { border-top: 1px solid #000; }

    .col-sl { flex: 0 0 4%; justify-content: center; text-align: center; }
    .col-desc {
      flex: 0 0 33%;
      text-align: left;
    }
    .item-row > .col-desc {
      display: block;
      align-self: stretch;
      white-space: normal;
      line-height: 1.2;
      padding-top: 3px;
      padding-bottom: 3px;
    }
    .items-header > .col-desc { text-align: center; }
    .col-hsn { flex: 0 0 8%; justify-content: center; text-align: center; }
    .col-qty { flex: 0 0 9%; justify-content: flex-end; text-align: right; }
    .col-rate { flex: 0 0 12%; justify-content: flex-end; text-align: right; }
    .col-discount { flex: 0 0 10%; justify-content: flex-end; text-align: right; }
    .col-gst { flex: 0 0 8%; justify-content: flex-end; text-align: right; }
    .col-amt { flex: 0 0 16%; justify-content: flex-end; text-align: right; }
    .col-rate,
    .col-discount,
    .col-amt,
    .grand-total {
      font-family: 'Noto Sans', 'DejaVu Sans', 'Arial Unicode MS', Arial, Helvetica, sans-serif;
    }

    .item-entry-title {
      display: block;
      font-weight: 600;
      color: #111827;
    }

    .item-entry-description {
      display: block;
      color: #4b5563;
      font-size: 8px;
      margin-top: 1px;
      white-space: normal;
    }

    .total-row {
      display: flex;
      border-top: 1px solid #000;
      min-height: 28px;
      font-weight: bold;
    }

    .total-row.total-row-no-items { border-top: none; }

    .total-row > div {
      border-right: 1px solid #000;
      display: flex;
      align-items: center;
      padding: 4px 3px;
      font-size: 9px;
    }

    .total-row > div:last-child { border-right: none; }

    .grand-total {
      font-size: 12px;
      font-weight: bold;
      color: #000;
    }

    .amount-words {
      border: 1px solid #000;
      border-bottom: none;
      padding: 3px 6px;
      display: flex;
      justify-content: space-between;
      gap: 8px;
      font-size: 9px;
    }

    .amount-words .value {
      font-weight: bold;
    }

    .tax-table-wrap {
      border: 1px solid #000;
      border-top: none;
    }

    .tax-table {
      width: 100%;
      border-collapse: collapse;
    }

    .tax-table th,
    .tax-table td {
      border: 1px solid #000;
      padding: 3px 4px;
      font-size: 8px;
      text-align: center;
    }

    .tax-table .text-right { text-align: right; }
    .tax-table .strong-row td { font-weight: bold; }

    .tax-words {
      font-size: 9px;
      padding: 4px 8px;
    }

    .tax-gap-bridge {
      border-left: 1px solid #000;
      border-right: 1px solid #000;
      border-top: 1px solid #000;
      height: 0;
    }

    .footer {
      display: flex;
      border: 1px solid #000;
      border-top: none;
    }

    .footer-left {
      width: 60%;
      border-right: 1px solid #000;
      padding: 8px;
      font-size: 8px;
      line-height: 1.45;
    }

    .footer-right {
      width: 40%;
      padding: 8px;
      font-size: 9px;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      min-height: 95px;
      text-align: right;
    }

    .signature { font-weight: bold; margin-top: 24px; }

    .computer-note {
      border: 1px solid #000;
      border-top: none;
      text-align: center;
      font-size: 9px;
      padding: 5px 6px;
    }

    .text-right { text-align: right; }
  </style>
</head>
<body>
  <div class="invoice-page">
    <div class="title">Quotation</div>

    <div class="main-box no-break">
      <div class="main-row">
        <div class="left-col">
          <div class="company-header">
            <div class="logo-box">
              ${
                document.issuer.logoDataUri
                  ? `<img src="${escapeHtml(document.issuer.logoDataUri)}" alt="Issuer Logo">`
                  : '<div class="logo-placeholder">No Logo</div>'
              }
            </div>
            <div class="company-info">
              <div class="company-name">${escapeHtml(issuedByName)}</div>
              <div>${labeledValue('Vyapar ID', document.issuer.vyaparId)}</div>
              <div>${labeledValue('Owner', document.issuer.ownerName)}</div>
              <div>${labeledValue('E-Mail', document.issuer.email)}</div>
              <div>${labeledValue('Phone', document.issuer.phone)}</div>
              <div>${labeledValue('GSTIN/UIN', document.issuer.gstNumber)}</div>
              <div>${labeledValue('State', [
                document.issuer.gstState,
                document.issuer.gstStateCode && `Code ${document.issuer.gstStateCode}`,
              ].filter((value) => !!value).join(', '))}</div>
              <div>${labeledValue('Address', buildAddressBlock(document.issuer).replaceAll('<br>', ', '))}</div>
            </div>
          </div>

          <div class="party-section">
            <div class="party-header">
              <div class="party-label">Consignee (Ship to)</div>
              <div class="party-logo">
                ${
                  document.party.logoDataUri
                    ? `<img src="${escapeHtml(document.party.logoDataUri)}" alt="Party Logo">`
                    : ''
                }
              </div>
            </div>
            <div class="party-name">${escapeHtml(partyName)}</div>
            <div class="party-details">
              ${labeledValue('Vyapar ID', document.party.vyaparId)}<br>
              ${labeledValue('Contact', document.party.ownerName)}<br>
              ${labeledValue('Phone', document.party.phone)}<br>
              ${labeledValue('E-Mail', document.party.email)}<br>
              ${labeledValue('GSTIN/UIN', document.party.gstNumber)}<br>
              ${labeledValue('State', [
                document.party.gstState,
                document.party.gstStateCode && `Code ${document.party.gstStateCode}`,
              ].filter((value) => !!value).join(', '))}<br>
              ${labeledValue('Bank Name', document.party.bankName)}<br>
              ${labeledValue('A/C Number', document.party.bankAccountNumber)}<br>
              ${labeledValue('Address', buildAddressBlock(document.party).replaceAll('<br>', ', '))}
            </div>
          </div>
        </div>

        <div class="right-col">
          <div class="detail-row">
            <div class="detail-cell w30">Quotation No.</div>
            <div class="detail-cell w70 detail-value-nowrap">${escapeHtml(document.quotationNumber || '-')}</div>
          </div>
          <div class="detail-row">
            <div class="detail-cell w25">Dated</div>
            <div class="detail-cell w25">${formatIndianDate(document.quotationDate)}</div>
            <div class="detail-cell w25">Valid Until</div>
            <div class="detail-cell w25">${formatIndianDate(document.validTillDate)}</div>
          </div>
          <div class="detail-row">
            <div class="detail-cell w25">Validity (Days)</div>
            <div class="detail-cell w25">${document.validityDays}</div>
            <div class="detail-cell w25">Status</div>
            <div class="detail-cell w25">${escapeHtml(document.statusLabel)}</div>
          </div>
          <div class="detail-row">
            <div class="detail-cell w25">Revision</div>
            <div class="detail-cell w25">R${document.revision}</div>
            <div class="detail-cell w25">Financial Year</div>
            <div class="detail-cell w25">${escapeHtml(document.financialYear || '-')}</div>
          </div>
          <div class="detail-row">
            <div class="detail-cell w25">Sender ID</div>
            <div class="detail-cell w25 detail-value-nowrap">${escapeHtml(document.createdByVyaparId || '-')}</div>
            <div class="detail-cell w25">Recipient ID</div>
            <div class="detail-cell w25 detail-value-nowrap">${escapeHtml(document.recipientVyaparId || '-')}</div>
          </div>
          <div class="detail-row">
            <div class="detail-cell w100">Tax Mode: ${
              document.gstTotal > 0
                ? document.isIntraStateTax
                  ? 'GST (Intra-State: CGST + SGST)'
                  : 'GST (Inter-State: IGST)'
                : 'Non-GST'
            }</div>
          </div>
          ${
            document.recipientMessage.trim().length > 0
              ? `
          <div class="detail-row">
            <div class="detail-cell w100">Message: ${escapeHtml(document.recipientMessage)}</div>
          </div>
              `
              : ''
          }
        </div>
      </div>
    </div>

    <div class="items-section">
      <div class="items-header">
        <div class="col-sl">Sl No.</div>
        <div class="col-desc">Item / Description</div>
        <div class="col-hsn">HSN</div>
        <div class="col-qty">Qty</div>
        <div class="col-rate">Rate (${RUPEE_SYMBOL})</div>
        <div class="col-discount">Discount</div>
        <div class="col-gst">GST %</div>
        <div class="col-amt">Total (${RUPEE_SYMBOL})</div>
      </div>

      <div class="items-body">
        ${document.items
          .map((item) => `
          <div class="item-row">
            <div class="col-sl">${item.serialNumber}</div>
            <div class="col-desc">${itemDescription(item)}</div>
            <div class="col-hsn">${escapeHtml(item.hsnCode || '-')}</div>
            <div class="col-qty">${formatQuantity(item.quantity)} ${escapeHtml(item.unit)}</div>
            <div class="col-rate">${formatIndianAmount(item.rate)}</div>
            <div class="col-discount">${escapeHtml(itemDiscountText(item))}</div>
            <div class="col-gst">${formatIndianAmount(item.gstPercent)}%</div>
            <div class="col-amt">${formatIndianAmount(item.lineTotal)}</div>
          </div>
          `)
          .join('')}
        ${Array.from({ length: fillerRowsCount })
          .map(() => `
          <div class="item-row">
            <div class="col-sl"></div>
            <div class="col-desc"></div>
            <div class="col-hsn"></div>
            <div class="col-qty"></div>
            <div class="col-rate"></div>
            <div class="col-discount"></div>
            <div class="col-gst"></div>
            <div class="col-amt"></div>
          </div>
          `)
          .join('')}
      </div>

      <div class="total-row${hasItemRows ? '' : ' total-row-no-items'}">
        <div class="col-sl"></div>
        <div class="col-desc text-right">Total</div>
        <div class="col-hsn"></div>
        <div class="col-qty">${formatQuantity(totalQuantity)}</div>
        <div class="col-rate"></div>
        <div class="col-discount"></div>
        <div class="col-gst"></div>
        <div class="col-amt grand-total">${RUPEE_SYMBOL} ${formatIndianAmount(document.grandTotal)}</div>
      </div>
    </div>

    <div class="amount-words no-break">
      <div>
        Amount Chargeable (in words)<br>
        <span class="value">${escapeHtml(amountToWordsInr(document.grandTotal))}</span>
      </div>
      <div>E. &amp; O.E</div>
    </div>

    ${
      hasTaxBreakdown
        ? buildTaxTableHtml(document)
        : '<div class="tax-gap-bridge" aria-hidden="true"></div>'
    }

    <div class="footer no-break">
      <div class="footer-left">
        <strong>Declaration</strong><br>
        This quotation is valid until ${formatIndianDate(document.validTillDate)} and is subject to final confirmation.<br><br>
        <strong>Notes:</strong><br>
        ${notesHtml}<br><br>
        <strong>Terms &amp; Conditions:</strong><br>
        ${termsHtml}
      </div>
      <div class="footer-right">
        <div>${labeledValue('Bank', document.issuer.bankName)}</div>
        <div>${labeledValue('A/C No.', document.issuer.bankAccountNumber)}</div>
        <div>${labeledValue('A/C Holder', document.issuer.bankAccountHolderName)}</div>
        <div>${labeledValue('IFSC', document.issuer.bankIfscCode)}</div>
        <div>${labeledValue('Branch', document.issuer.bankBranch)}</div>
        <div>for <strong>${escapeHtml(issuedByName)}</strong></div>
        <div class="signature">Authorised Signatory</div>
      </div>
    </div>

    <div class="computer-note">This is a computer generated quotation</div>
  </div>
</body>
</html>
  `.trim();
}

async function resolveBrowserEngine(
  options: GeneratePdfOptions = {},
): Promise<BrowserEngine> {
  const preferServerlessChromium = options.preferServerlessChromium ?? true;
  const localExecutablePath = resolveLocalBrowserExecutablePath();
  const canUseServerlessChromium = process.platform !== 'win32';

  if (preferServerlessChromium && canUseServerlessChromium) {
    try {
      configureVercelChromiumRuntime();
      const chromiumModule = await import('@sparticuz/chromium');
      const chromium = resolveDefaultExport(chromiumModule) as {
        args?: string[];
        headless?: boolean | 'new';
        executablePath?: () => Promise<string>;
        font?: (input: string) => Promise<string>;
      };
      await preloadChromiumUnicodeFonts(chromium);
      const puppeteerCoreModule = await import('puppeteer-core');
      const launcher = resolveDefaultExport(
        puppeteerCoreModule,
      ) as unknown as PuppeteerLauncher;

      const executablePath = typeof chromium.executablePath === 'function'
        ? await chromium.executablePath()
        : '';

      if (hasUsableExecutablePath(executablePath)) {
        return {
          launcher,
          launchOptions: {
            executablePath,
            headless: chromium.headless ?? 'new',
            args: [...(chromium.args ?? []), ...COMMON_CHROMIUM_ARGS],
          },
        };
      }
    } catch (_) {
      // fallback below
    }
  }

  const puppeteerModule = await import('puppeteer');
  const launcher = resolveDefaultExport(
    puppeteerModule,
  ) as unknown as PuppeteerLauncher;

  return {
    launcher,
    launchOptions: {
      headless: 'new',
      args: COMMON_CHROMIUM_ARGS,
      ...(localExecutablePath.length > 0
        ? { executablePath: localExecutablePath }
        : {}),
    },
  };
}

export async function generateQuotationPdfBuffer(
  document: PdfQuotationDocument,
  options: GeneratePdfOptions = {},
): Promise<Buffer> {
  const html = buildQuotationHtml(document);
  const engine = await resolveBrowserEngine(options);
  const browser = await engine.launcher.launch(engine.launchOptions);

  try {
    const page = await browser.newPage();
    await page.setViewport({
      width: A4_WIDTH_PX,
      height: A4_HEIGHT_PX,
      deviceScaleFactor: 2,
    });
    await page.setContent(html, {
      waitUntil: ['domcontentloaded', 'networkidle0'],
    });

    const rawPdf = await page.pdf({
      format: 'A4',
      printBackground: true,
      preferCSSPageSize: true,
      displayHeaderFooter: true,
      headerTemplate: '<div></div>',
      footerTemplate: `
        <div style="width:100%;font-size:8px;color:#4b5563;padding:0 10mm;text-align:right;">
          Page <span class="pageNumber"></span> of <span class="totalPages"></span>
        </div>
      `,
      margin: {
        top: '10mm',
        right: '10mm',
        bottom: '16mm',
        left: '10mm',
      },
    });

    const pdfBuffer = Buffer.isBuffer(rawPdf) ? rawPdf : Buffer.from(rawPdf);

    await page.close();
    return pdfBuffer;
  } finally {
    await browser.close();
  }
}

export async function generateQuotationPdfFromFirestore(
  input: BuildQuotationPdfDataInput,
  options: GeneratePdfOptions = {},
): Promise<Buffer> {
  const document = await buildQuotationPdfDataFromFirestore(input);
  return generateQuotationPdfBuffer(document, options);
}

export function sanitizeFileName(raw: string): string {
  const normalized = raw.trim();
  if (!normalized) return 'quotation';
  return normalized.replaceAll(/[\\/:*?"<>|]+/g, '_');
}
