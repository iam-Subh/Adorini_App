/// The policy documents shown under Profile → Legal & Policies.
///
/// ⚠ DRAFTS. Written from how the app and backend actually behave (3-day
/// return window, WhatsApp codes, Cashfree, Delhivery, account deletion), so
/// they are accurate about the product, but they are not legal advice. The
/// client must review them, fill every [BRACKETED] placeholder, and ideally
/// have them checked by a lawyer. Once approved:
///   1. replace the text below with the final wording,
///   2. set [legalContentIsDraft] to false (removes the "draft" banner),
///   3. host the same Privacy Policy at a public URL — both app stores ask
///      for one in the listing.
library;

/// While true, every policy screen shows a "draft" banner so unapproved text
/// cannot quietly ship.
const bool legalContentIsDraft = true;

class LegalSection {
  const LegalSection(this.heading, this.body);

  final String heading;
  final String body;
}

class LegalDocument {
  const LegalDocument({
    required this.id,
    required this.title,
    required this.summary,
    required this.lastUpdated,
    required this.sections,
  });

  final String id;
  final String title;

  /// One line for the list screen.
  final String summary;
  final String lastUpdated;
  final List<LegalSection> sections;
}

const String _company = '[Company legal name]';
const String _supportEmail = '[support email]';
const String _supportPhone = '[support WhatsApp number]';
const String _address = '[registered business address]';

const LegalDocument privacyPolicy = LegalDocument(
  id: 'privacy',
  title: 'Privacy Policy',
  summary: 'What we collect, why, and how to delete it',
  lastUpdated: '[date]',
  sections: <LegalSection>[
    LegalSection(
      'Who we are',
      'Adorini is operated by $_company, $_address ("we", "us"). This policy '
          'explains what personal information the Adorini app collects and how '
          'it is used.',
    ),
    LegalSection(
      'What we collect',
      '• Account details: your mobile number, and optionally your name, email '
          'address, gender and profile photo.\n'
          '• If you sign in with Google: your Google account ID, name and email '
          'address.\n'
          '• Delivery addresses: recipient name, phone number and address.\n'
          '• Orders, returns and payments: what you bought, amounts, and payment '
          'status. Card and UPI details are entered on Cashfree\'s secure page '
          'and are never seen or stored by us.\n'
          '• Content you submit: product reviews, review photos and size '
          'enquiries.\n'
          '• Activity in the app such as your cart, wishlist and searches, used '
          'to run those features.',
    ),
    LegalSection(
      'How we use it',
      '• To sign you in: we send one-time codes to your mobile number on '
          'WhatsApp.\n'
          '• To process, deliver and support your orders, returns and refunds.\n'
          '• To send order updates on WhatsApp (for example, cash-on-delivery '
          'confirmation codes and delivery updates).\n'
          '• To run referrals and store credit.\n'
          '• To keep the service secure and prevent fraud.',
    ),
    LegalSection(
      'Who we share it with',
      'Only with the services needed to run Adorini, and only what each needs:\n'
          '• Cashfree Payments — to take online payments.\n'
          '• Delhivery — your delivery name, phone number and address, to ship '
          'your order.\n'
          '• Meta (WhatsApp Business) — your phone number, to send codes and '
          'order updates.\n'
          '• Google — if you choose Google sign-in.\n'
          '• Cloud hosting and storage providers that host our servers and '
          'images.\n'
          'We do not sell your personal information. We may disclose it where '
          'required by law.',
    ),
    LegalSection(
      'How long we keep it',
      'We keep your information while your account is open. When you delete '
          'your account, we erase your personal details as described below. '
          'Order and invoice records are kept for as long as tax and accounting '
          'laws require, without your name, phone number or email attached to '
          'your account.',
    ),
    LegalSection(
      'Deleting your account',
      'You can delete your account at any time from Profile → Settings → '
          'Delete account. This permanently removes your name, email, phone '
          'number, Google link, profile photo, saved addresses, cart, wishlist '
          'and reviews, and signs you out on every device. Any remaining store '
          'credit is forfeited. Accounts with an order or return still in '
          'progress can be deleted once it is completed.',
    ),
    LegalSection(
      'Your rights',
      'You can view and update your profile in the app, and request a copy or '
          'correction of your information by contacting us. You may withdraw '
          'consent by deleting your account.',
    ),
    LegalSection(
      'Security',
      'Data is sent over encrypted connections, sign-in tokens are stored in '
          'your device\'s secure storage, and payments are handled by a '
          'PCI-DSS compliant payment gateway.',
    ),
    LegalSection(
      'Children',
      'Adorini is not intended for anyone under 18. We do not knowingly '
          'collect information from children.',
    ),
    LegalSection(
      'Grievance Officer',
      'In accordance with the Information Technology Act, 2000 and the rules '
          'under it, our Grievance Officer is [name], reachable at '
          '[grievance email], $_address. We will acknowledge complaints within '
          '24 hours and resolve them within [15] days.',
    ),
    LegalSection(
      'Changes and contact',
      'We will post any changes to this policy in the app. Questions: '
          '$_supportEmail or WhatsApp $_supportPhone.',
    ),
  ],
);

const LegalDocument termsOfUse = LegalDocument(
  id: 'terms',
  title: 'Terms of Use',
  summary: 'The rules for using Adorini and buying from us',
  lastUpdated: '[date]',
  sections: <LegalSection>[
    LegalSection(
      'Agreement',
      'By creating an account or placing an order you agree to these terms. '
          'Adorini is operated by $_company, $_address.',
    ),
    LegalSection(
      'Your account',
      'You must be 18 or older and give accurate information. You are '
          'responsible for activity on your account; your mobile number is how '
          'you sign in, so keep access to it secure.',
    ),
    LegalSection(
      'Products and prices',
      'We try to show colours, fabrics and measurements accurately, but '
          'handcrafted and printed garments can vary slightly, and screens show '
          'colour differently. Prices are in Indian Rupees and include '
          '[applicable taxes / GST]. The price charged is the one shown at '
          'checkout.',
    ),
    LegalSection(
      'Orders',
      'An order is accepted once it is confirmed: online orders when payment '
          'succeeds, cash-on-delivery orders when you enter the code we send on '
          'WhatsApp. Unconfirmed cash-on-delivery orders are cancelled '
          'automatically after 24 hours. We may cancel an order if an item is '
          'unavailable or a price was clearly shown in error, and will refund '
          'anything you paid.',
    ),
    LegalSection(
      'Payments',
      'Online payments are processed by Cashfree Payments. Cash on delivery is '
          'available on eligible orders. Store credit from referrals or refunds '
          'can be used at checkout and has no cash value.',
    ),
    LegalSection(
      'Offers, coupons and referrals',
      'Coupons and offers have their own conditions and may be withdrawn. '
          'Referral credit is added when the referred friend\'s first order is '
          'delivered. We may withhold credit gained through misuse.',
    ),
    LegalSection(
      'Reviews and content',
      'Reviews and photos you post must be honest and your own, and must not '
          'be offensive or infringe anyone\'s rights. You allow us to display '
          'them in the app. We may remove content that breaks these rules.',
    ),
    LegalSection(
      'Acceptable use',
      'Do not misuse the app, attempt to access other accounts, or interfere '
          'with the service. We may suspend accounts that do.',
    ),
    LegalSection(
      'Liability',
      'To the extent permitted by law, our liability for any order is limited '
          'to the amount you paid for it. Nothing here limits your rights under '
          'the Consumer Protection Act, 2019.',
    ),
    LegalSection(
      'Governing law',
      'These terms are governed by the laws of India. Courts at [city] have '
          'jurisdiction.',
    ),
    LegalSection(
      'Contact',
      '$_supportEmail · WhatsApp $_supportPhone · $_address',
    ),
  ],
);

const LegalDocument returnsPolicy = LegalDocument(
  id: 'returns',
  title: 'Returns & Refunds',
  summary: 'Return within 3 days of delivery',
  lastUpdated: '[date]',
  sections: <LegalSection>[
    LegalSection(
      'Return window',
      'You can request a return within 3 days of delivery, from My Orders → '
          'your order → Return an item. Each item is returned separately.',
    ),
    LegalSection(
      'Reasons we accept',
      'Size too small or too large, quality not as expected, wrong item '
          'received, damaged on arrival, colour different from the photos, '
          'changed your mind, or other reasons you describe. '
          '[State any reasons that are not accepted, or items that cannot be '
          'returned, e.g. altered or used garments.]',
    ),
    LegalSection(
      'Condition',
      'Items must be unused, unwashed and unaltered, with original tags and '
          'packaging. [Pickup or self-ship: describe how the item gets back to '
          'you.]',
    ),
    LegalSection(
      'Refunds',
      '[Choose and describe: refunds to the original payment method, or as '
          'Adorini store credit, or the buyer\'s choice.] Refunds are issued '
          'once the returned item reaches us and passes inspection, within '
          '[7] working days. For cash-on-delivery orders, [describe how the '
          'refund is paid, e.g. store credit or bank transfer].',
    ),
    LegalSection(
      'Cancellations',
      'You can cancel an order from My Orders until it is shipped. Any store '
          'credit used is returned straight away; [describe the refund of the '
          'online payment and its timeline].',
    ),
    LegalSection(
      'Help',
      'Questions about a return: $_supportEmail or WhatsApp $_supportPhone.',
    ),
  ],
);

const LegalDocument shippingPolicy = LegalDocument(
  id: 'shipping',
  title: 'Shipping Policy',
  summary: 'Delivery charges, timelines and failed deliveries',
  lastUpdated: '[date]',
  sections: <LegalSection>[
    LegalSection(
      'Where we deliver',
      'We deliver across India through Delhivery. [Note any PIN codes or '
          'regions not served.]',
    ),
    LegalSection(
      'Delivery charges',
      'Delivery is free on orders of ₹3,000 or more. A delivery charge of ₹49 '
          'applies below that. [Confirm both amounts.]',
    ),
    LegalSection(
      'Timelines',
      'Orders are usually dispatched within [1–2] working days and delivered '
          'within [3–7] working days of dispatch, depending on location. You '
          'can track your order in My Orders.',
    ),
    LegalSection(
      'Cash on delivery',
      'Cash-on-delivery orders must be confirmed with the code we send on '
          'WhatsApp. Orders not confirmed within 24 hours are cancelled '
          'automatically.',
    ),
    LegalSection(
      'Changing the address',
      'You can change the delivery address from My Orders until the order is '
          'shipped.',
    ),
    LegalSection(
      'Missed deliveries',
      'If the courier cannot deliver, we will message you on WhatsApp to ask '
          'whether you still want the order, and you can request another '
          'attempt from the app. If we do not hear back within 24 hours, or '
          'after 3 unsuccessful attempts, the order is cancelled and returned '
          'to us.',
    ),
    LegalSection(
      'Help',
      'Delivery questions: $_supportEmail or WhatsApp $_supportPhone.',
    ),
  ],
);

const List<LegalDocument> legalDocuments = <LegalDocument>[
  privacyPolicy,
  termsOfUse,
  returnsPolicy,
  shippingPolicy,
];
