import { LEGAL_VERSION, OPERATOR } from './operator'

/**
 * Legal documents, rendered as plain text by LegalView (never as HTML).
 *
 * These drafts follow the GDPR, the Dutch Civil Code and the EU rules on consumer reviews
 * (Omnibus Directive 2019/2161), but they are NOT legal advice: have them reviewed by a lawyer
 * before launch and replace every [PLACEHOLDER] via the VITE_LEGAL_* variables.
 */

export interface LegalLink {
  label: string
  href: string
}

export interface LegalSection {
  heading: string
  paragraphs?: string[]
  items?: string[]
  links?: LegalLink[]
}

export interface LegalDocument {
  title: string
  updated: string
  intro?: string
  sections: LegalSection[]
}

export type LegalDocumentId = 'privacy' | 'terms' | 'reviews' | 'imprint' | 'attributions'

const op = OPERATOR
const controller = `${op.legalName.text} (trading as ${op.tradeName}), ${op.address.text}, KvK ${op.kvkNumber.text}`

export const LEGAL_DOCUMENTS: Record<LegalDocumentId, LegalDocument> = {
  privacy: {
    title: 'Privacy Policy',
    updated: LEGAL_VERSION,
    intro:
      'This policy explains which personal data VerhuisVriend processes, why, on which legal basis, for how long, and which rights you have under the General Data Protection Regulation (GDPR).',
    sections: [
      {
        heading: '1. Controller',
        paragraphs: [
          `The controller for the processing described here is ${controller}. Contact: ${op.email.text}.`,
          'We have not appointed a Data Protection Officer because we are not required to; privacy questions can be sent to the contact address above.',
        ],
      },
      {
        heading: '2. Data we process',
        items: [
          'Account data: name, email address, password (stored only as a bcrypt hash), optional phone number, preferred language, the version and date of the terms you accepted, last sign-in time.',
          'Planner data you enter: moves (dates, from/to locations, budget, chosen company and neighborhood), tasks and notes. These are visible only to you.',
          'Reviews you publish: rating, comment and your first name (shown publicly), and whether you completed a move with that company in the planner ("verified move").',
          'Company claims: KvK number, your job title and an optional message, used to check that you represent the company.',
          'Reports you file about reviews: reason and optional details.',
          'Session data: for each signed-in device, a hashed session token, its expiry and the browser user agent.',
          'Technical data: your IP address is used in memory for rate limiting (abuse protection) and is not written to our database. Web server logs may contain request paths and your user ID.',
        ],
      },
      {
        heading: '3. Purposes and legal bases',
        items: [
          'Providing your account and the planner — performance of a contract (Art. 6(1)(b) GDPR).',
          'Publishing reviews and company listings, moderating content and verifying company representatives — our legitimate interest in a trustworthy platform (Art. 6(1)(f)).',
          'Security: rate limiting, session management and abuse prevention — legitimate interest (Art. 6(1)(f)).',
          'Complying with legal obligations, such as answering lawful requests from authorities — Art. 6(1)(c).',
        ],
        paragraphs: [
          'We do not sell personal data, do not show advertising, do not build profiles and do not use analytics or tracking cookies.',
        ],
      },
      {
        heading: '4. Cookies and local storage',
        paragraphs: [
          'We do not set cookies. When you sign in, your session token and language preference are stored in your browser’s local storage. This is strictly necessary to keep you signed in and therefore does not require consent.',
        ],
      },
      {
        heading: '5. Recipients and processors',
        items: [
          `Hosting: ${op.hostingProvider.text}, which stores our servers and database as a processor under a data processing agreement.`,
          'Map tiles: when a page shows a map, your browser loads map images directly from the OpenStreetMap Foundation tile servers (United Kingdom), which therefore receive your IP address. See the OSMF privacy policy.',
          'Public reviews: your first name, rating and comment are visible to everyone.',
          'Company representatives do not receive your contact details.',
        ],
        links: [{ label: 'OpenStreetMap Foundation privacy policy', href: 'https://osmfoundation.org/wiki/Privacy_Policy' }],
      },
      {
        heading: '6. International transfers',
        paragraphs: [
          'We aim to keep all data within the European Economic Area. Map-tile requests go to the United Kingdom, which benefits from an EU adequacy decision.',
        ],
      },
      {
        heading: '7. Retention',
        items: [
          'Account, planner data, reviews, claims and reports: until you delete your account. Deleting your account removes them immediately; reviews are removed from company ratings at the same time.',
          'Session tokens: until they expire (30 days by default) or you sign out.',
          'Server logs: at most 30 days.',
          'Backups: overwritten within 30 days.',
        ],
      },
      {
        heading: '8. Your rights',
        items: [
          'Access and portability: download all your data as JSON from Account → Your data.',
          'Rectification: edit your profile, moves, notes and reviews at any time.',
          'Erasure: delete your account from Account → Danger zone.',
          'Restriction and objection: contact us at the address above.',
          `Complaints: you may lodge a complaint with the Dutch Data Protection Authority (Autoriteit Persoonsgegevens) or the authority in your country.`,
        ],
        links: [{ label: 'Autoriteit Persoonsgegevens', href: 'https://autoriteitpersoonsgegevens.nl/en' }],
      },
      {
        heading: '9. Security',
        paragraphs: [
          'Passwords are hashed with bcrypt, session tokens are stored only as SHA-256 hashes, all traffic is encrypted with HTTPS, and every request is checked so you can only access your own data.',
        ],
      },
      {
        heading: '10. Age',
        paragraphs: ['VerhuisVriend is intended for people aged 16 or older.'],
      },
      {
        heading: '11. Changes',
        paragraphs: [
          'We will announce material changes on this page and, where required, ask for your agreement again. The version date is shown at the top.',
        ],
      },
    ],
  },

  terms: {
    title: 'Terms of Service',
    updated: LEGAL_VERSION,
    intro: `These terms govern your use of VerhuisVriend, operated by ${controller}.`,
    sections: [
      {
        heading: '1. The service',
        paragraphs: [
          'VerhuisVriend helps you research neighborhoods, find moving companies and plan a move in the Netherlands. We are an information platform: we do not carry out moves, and any agreement you make with a moving company is solely between you and that company.',
        ],
      },
      {
        heading: '2. Accounts',
        items: [
          'You must be at least 16 years old and provide accurate information.',
          'Keep your password confidential. You are responsible for activity on your account.',
          'You can delete your account at any time from the Account page.',
        ],
      },
      {
        heading: '3. Acceptable use',
        items: [
          'Do not post unlawful, misleading, discriminatory or offensive content, or personal data of other people.',
          'Do not write fake reviews, review your own business or a competitor, or offer or accept incentives for reviews.',
          'Do not attempt to access other users’ data, disrupt the service, or scrape it at scale.',
        ],
      },
      {
        heading: '4. Your content',
        paragraphs: [
          'You keep ownership of the reviews and other content you publish. You grant us a non-exclusive, royalty-free licence to display it on VerhuisVriend for as long as it is online. We may remove content that breaks these terms or the review policy.',
        ],
      },
      {
        heading: '5. Company listings',
        paragraphs: [
          'Listings may come from OpenStreetMap, from users or from the companies themselves. Listings marked "unverified" have not been confirmed by the company and may be outdated. A representative can claim a listing; we approve a claim after checking the KvK number against the public Chamber of Commerce register. Prices shown are indicative and published by the companies themselves.',
        ],
      },
      {
        heading: '6. Neighborhood data',
        paragraphs: [
          'Neighborhood statistics are official open data from Statistics Netherlands (CBS) and are shown for general information. They describe averages for a whole district and may be one or more years old. Always check the details of a specific home yourself.',
        ],
      },
      {
        heading: '7. Availability and liability',
        paragraphs: [
          'The service is provided free of charge and "as is". We do our best to keep it available and accurate but cannot guarantee it. To the extent permitted by law, we are not liable for indirect damage or for damage resulting from information supplied by third parties (companies, users or data providers). Nothing in these terms limits liability that cannot be limited under Dutch law, such as liability for intent or gross negligence.',
        ],
      },
      {
        heading: '8. Changes and termination',
        paragraphs: [
          'We may update these terms; material changes will be announced in advance. We may suspend accounts that seriously or repeatedly break these terms.',
        ],
      },
      {
        heading: '9. Law and disputes',
        paragraphs: [
          'Dutch law applies. Disputes are submitted to the competent court in the Netherlands, without prejudice to the mandatory protection consumers enjoy in their country of residence.',
        ],
      },
      {
        heading: '10. Contact',
        paragraphs: [`Questions or complaints: ${op.email.text}.`],
      },
    ],
  },

  reviews: {
    title: 'How reviews work',
    updated: LEGAL_VERSION,
    intro:
      'EU consumer law requires platforms to explain whether and how they make sure reviews come from real customers. This is how reviews on VerhuisVriend work.',
    sections: [
      {
        heading: 'Who can write a review',
        items: [
          'Anyone with a VerhuisVriend account can review a moving company — one review per account per company. Editing replaces your earlier review.',
          'Representatives of a company cannot review that company.',
          'We do not pay for reviews or offer anything in return for them, and companies cannot buy, remove or hide reviews.',
        ],
      },
      {
        heading: 'What "verified move" means',
        paragraphs: [
          'A review shows the "verified move" label when, at the time of writing, its author had a move in the VerhuisVriend planner that used this company and was marked as completed. This shows the author planned a move with the company on our platform; it is not proof of purchase, and we do not check invoices. Reviews without the label are not verified in any way.',
        ],
      },
      {
        heading: 'Ranking and ratings',
        items: [
          'All published reviews are shown, positive or negative, newest first.',
          'A company’s rating is the plain average of all visible reviews.',
          'In the company list, verified listings appear first, followed by the highest rated. We do not accept payment for ranking.',
        ],
      },
      {
        heading: 'Reporting and moderation',
        paragraphs: [
          'Anyone signed in can report a review that is fake, offensive, spam, written with a conflict of interest, or contains personal data. A moderator assesses each report. Reviews that break the rules are hidden and no longer count towards the rating. Companies cannot remove reviews just because they are negative.',
        ],
      },
    ],
  },

  imprint: {
    title: 'Legal notice',
    updated: LEGAL_VERSION,
    sections: [
      {
        heading: 'Operator',
        items: [
          `${op.legalName.text}, trading as ${op.tradeName}`,
          op.address.text,
          `Chamber of Commerce (KvK): ${op.kvkNumber.text}`,
          `VAT: ${op.vatNumber.text}`,
          `Email: ${op.email.text}`,
        ],
      },
      {
        heading: 'Disclaimer',
        paragraphs: [
          'VerhuisVriend does not arrange or carry out moves. Information about companies and neighborhoods is provided for general information; see the Terms of Service.',
        ],
      },
    ],
  },

  attributions: {
    title: 'Data sources & licences',
    updated: LEGAL_VERSION,
    sections: [
      {
        heading: 'Neighborhood statistics',
        paragraphs: [
          'Source: CBS — Statistics Netherlands, "Kerncijfers wijken en buurten", via the PDOK API "CBS Wijken en Buurten". Licensed under CC BY 4.0. District centroids are computed by VerhuisVriend from the official boundaries.',
        ],
        links: [
          { label: 'CBS open data', href: 'https://www.cbs.nl/en-gb/our-services/open-data' },
          { label: 'PDOK — CBS Wijken en Buurten', href: 'https://api.pdok.nl/cbs/wijken-en-buurten-2024/ogc/v1' },
          { label: 'CC BY 4.0', href: 'https://creativecommons.org/licenses/by/4.0/' },
        ],
      },
      {
        heading: 'Moving companies and maps',
        paragraphs: [
          'Company listings marked as imported, and the map images, are based on OpenStreetMap data. © OpenStreetMap contributors. The data is available under the Open Database License (ODbL).',
        ],
        links: [
          { label: 'OpenStreetMap copyright and licence', href: 'https://www.openstreetmap.org/copyright' },
          { label: 'ODbL 1.0', href: 'https://opendatacommons.org/licenses/odbl/1-0/' },
        ],
      },
      {
        heading: 'Software',
        paragraphs: [
          'VerhuisVriend is built with Swift, Vapor, PostgreSQL, Vue, Leaflet and other open-source software, each under its own licence.',
        ],
      },
    ],
  },
}
