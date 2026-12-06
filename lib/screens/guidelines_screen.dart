import 'package:flutter/material.dart';

class GuidelinesScreen extends StatelessWidget {
  const GuidelinesScreen({super.key, required this.urdu});
  final bool urdu;

  @override
  Widget build(BuildContext context) {
    final sections = urdu
        ? <(String, IconData, List<String>)>[
            ('رجسٹریشن کی رہنمائی', Icons.person_add_alt_1, [
              'سب سے پہلے معلوم کریں کہ آپ کی خدمات بلوچستان سیلز ٹیکس آن سروسز ایکٹ کے تحت قابلِ ٹیکس ہیں یا نہیں۔ اپنی سروس کی نوعیت اور متعلقہ قانونی شیڈول کی تصدیق کریں۔',
              'درخواست سے پہلے CNIC، NTN (اگر موجود ہو)، کاروباری نام، مکمل پتہ، موبائل نمبر، ای میل، کاروباری سرگرمیوں اور بینک اکاؤنٹ کی تفصیلات تیار رکھیں۔ کمپنی یا AOP کی صورت میں متعلقہ رجسٹریشن دستاویزات اور مجاز نمائندے کی تفصیلات بھی درکار ہو سکتی ہیں۔',
              'رجسٹریشن فارم میں درست معلومات درج کریں، تمام متعلقہ خدمات/سرگرمیاں منتخب کریں، منسلکات اور اعلانات کا جائزہ لیں اور درخواست جمع کرنے سے پہلے ہر اندراج کی تصدیق کریں۔',
              'اپنا پاس ورڈ محفوظ رکھیں اور کسی غیر متعلقہ شخص سے شیئر نہ کریں۔ رجسٹریشن نمبر اور درخواست کی رسید محفوظ کریں۔',
            ]),
            ('ماہانہ ریٹرن جمع کرانے کی رہنمائی', Icons.receipt_long, [
              'متعلقہ ٹیکس مدت منتخب کریں اور فروخت/خدمات، ان پٹ ٹیکس، ایڈجسٹمنٹس، ودہولڈنگ اور پہلے سے ادا شدہ رقم کے ریکارڈ جمع کریں۔',
              'Easy Mode میں سوالات کے جواب دیں یا تفصیلی موڈ میں متعلقہ خانوں اور ضمیموں میں اندراج کریں۔ پیشہ ورانہ/مقررہ ٹیکس ٹیمپلیٹ صرف اسی وقت منتخب کریں جب آپ کی سرگرمی اور اہلیت اس سے مطابقت رکھتی ہو۔',
              'Nil Return صرف اس وقت منتخب کریں جب متعلقہ مدت میں قانون کے مطابق قابلِ رپورٹ سرگرمی یا واجب الادا ٹیکس نہ ہو۔ پہلے سے درج معلومات اور قانونی تقاضوں کی تصدیق کریں۔',
              'حساب شدہ آؤٹ پٹ ٹیکس، قابلِ قبول ان پٹ ٹیکس، ایڈجسٹمنٹس اور قابلِ ادائیگی/واپسی رقم کا جائزہ لیں۔ رسیدیں، انوائسز اور دیگر معاون ریکارڈ محفوظ رکھیں۔',
              'آخری تاریخ سے پہلے ریٹرن جمع کریں۔ جمع کرانے کے بعد تصدیقی رسید/حوالہ نمبر محفوظ کریں اور ضرورت پڑنے پر متعلقہ مدت کا ریکارڈ دوبارہ چیک کریں۔',
            ]),
            ('چالان اور ادائیگی', Icons.payments_outlined, [
              'ریٹرن کے حساب سے واجب الادا رقم اور ادائیگی کی آخری تاریخ کی تصدیق کریں۔ صرف سرکاری طور پر منظور شدہ ادائیگی کے طریقے اور درست ٹیکس/چالان حوالہ استعمال کریں۔',
              'ادائیگی کے بعد بینک رسید، ٹرانزیکشن حوالہ اور چالان محفوظ رکھیں۔ اپنے ریکارڈ میں ادائیگی کی مطابقت چیک کریں۔',
              'اس ایپ میں چالان اور ادائیگی کی سہولت مظاہرے کے لیے مقامی ریکارڈ بناتی ہے؛ یہاں ادائیگی کرنے سے حقیقی رقم منتقل نہیں ہوتی۔',
            ]),
            ('BRA نوٹس کو سمجھنا اور جواب دینا', Icons.notifications_active_outlined, [
              'نوٹس موصول ہوتے ہی جاری کرنے والے دفتر، نوٹس نمبر، متعلقہ ٹیکس مدت، قانونی بنیاد، مطلوبہ معلومات اور جواب کی آخری تاریخ پڑھیں۔ نوٹس اور لفافہ/ای میل سمیت مکمل نقل محفوظ رکھیں۔',
              'نوٹس کو نظرانداز نہ کریں۔ متعلقہ ریٹرن، انوائسز، بینک ریکارڈ، ادائیگی رسیدیں اور دیگر ثبوت ترتیب دیں۔ ہر سوال کا واضح، دستاویزی اور بروقت جواب تیار کریں۔',
              'اگر معلومات یا وقت درکار ہو تو آخری تاریخ سے پہلے متعلقہ دفتر سے تحریری وضاحت یا مہلت کے طریقہ کار کے بارے میں دریافت کریں۔ کسی جواب یا توسیع کو منظور شدہ نہ سمجھیں جب تک تحریری تصدیق نہ ملے۔',
              'پیچیدہ، متنازع یا جرمانے والے معاملے میں مستند ٹیکس مشیر یا وکیل سے مشورہ لیں۔ جمع کرائے گئے جواب اور وصولی کا ثبوت محفوظ رکھیں۔',
              'اس ایپ میں نوٹس پڑھا ہوا یا حل شدہ نشان زد کرنا صرف مقامی ریکارڈ کی تبدیلی ہے؛ یہ BRA کو جواب جمع نہیں کراتا اور نہ ہی قانونی کارروائی ختم کرتا ہے۔',
            ]),
            ('ریکارڈ، تبدیلیاں اور ڈی رجسٹریشن', Icons.folder_open, [
              'ریٹرنز، انوائسز، حسابات، بینک اسٹیٹمنٹس، چالان، ادائیگی رسیدیں اور BRA کے ساتھ خط و کتابت محفوظ رکھیں۔ ریکارڈ رکھنے کی مدت اور طریقہ متعلقہ قانون/قواعد کے مطابق چیک کریں۔',
              'کاروباری نام، پتہ، رابطہ، ملکیت، شراکت داروں یا خدمات میں تبدیلی ہو تو مقررہ طریقہ کار اور مدت کے اندر متعلقہ اتھارٹی کو اطلاع دیں۔',
              'کاروبار بند ہونے یا رجسٹریشن ختم کرنے سے پہلے واجبات، زیرِ التوا ریٹرنز، نوٹس اور قانونی شرائط کی تصدیق کریں۔ ڈی رجسٹریشن خود بخود سابقہ واجبات ختم نہیں کرتی۔',
            ]),
          ]
        : <(String, IconData, List<String>)>[
            ('Taxpayer registration', Icons.person_add_alt_1, [
              'First determine whether your services are taxable under the Balochistan Sales Tax on Services Act. Confirm the nature of your service and the applicable legal schedule.',
              'Prepare your CNIC, NTN (if available), business name, complete address, mobile number, email, business activities and bank-account details. Companies and AOPs may also need registration documents and authorised-representative details.',
              'Complete the registration form accurately, select all relevant services/activities, review attachments and declarations, and verify every entry before submitting.',
              'Keep your password secure and do not share it. Retain your registration number and application acknowledgement.',
            ]),
            ('Monthly sales tax return filing', Icons.receipt_long, [
              'Select the relevant tax period and collect records for taxable services/sales, input tax, adjustments, withholding and tax already paid.',
              'Answer the Easy Mode questions or enter figures and annexures in the detailed mode. Use a profession-specific or fixed-tax template only if your activity and legal eligibility match it.',
              'Choose a nil return only when there was genuinely no reportable activity or tax payable for that period under applicable law. Verify prefilled information and filing requirements first.',
              'Review output tax, admissible input tax, adjustments and the final payable/refundable amount. Keep invoices, receipts and supporting records.',
              'File before the applicable due date. Save the acknowledgement/reference after filing and retain the period records for future verification.',
            ]),
            ('Challans and payments', Icons.payments_outlined, [
              'Confirm the amount due and payment deadline shown for the relevant return. Use only officially authorised payment channels and the correct tax/challan reference.',
              'After payment, retain the bank receipt, transaction reference and challan. Reconcile the payment against your tax records.',
              'The challan and payment features in this app create local demonstration records only; they do not transfer real money.',
            ]),
            ('Understanding and responding to BRA notices', Icons.notifications_active_outlined, [
              'When a notice arrives, identify the issuing office, notice number, tax period, legal basis, information requested and response deadline. Keep the complete notice and its envelope/email.',
              'Do not ignore the notice. Gather the relevant returns, invoices, bank records, payment receipts and other evidence. Prepare a clear, documented response to each point before the deadline.',
              'If you need clarification or more time, contact the relevant office in writing before the deadline and ask about the applicable procedure. Do not assume an extension has been granted unless confirmed in writing.',
              'For complex, disputed or penalty-related matters, consult a qualified tax practitioner or lawyer. Keep a copy of your response and proof of delivery.',
              'Marking a notice as read or resolved in this app changes only its local demonstration record; it does not submit a response to BRA or close a legal proceeding.',
            ]),
            ('Records, changes and deregistration', Icons.folder_open, [
              'Keep returns, invoices, accounts, bank statements, challans, payment receipts and correspondence with BRA. Check the applicable law/rules for record-retention periods and requirements.',
              'Notify the relevant authority of changes to business name, address, contact details, ownership, partners or services within the prescribed procedure and time.',
              'Before closing a business or seeking deregistration, check outstanding liabilities, pending returns, notices and legal conditions. Deregistration does not automatically cancel earlier liabilities.',
            ]),
          ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(urdu ? 'ٹیکس دہندگان کے لیے رہنما اصول' : 'Taxpayer guidance',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(urdu
                    ? 'رجسٹریشن، ریٹرن، ادائیگی اور نوٹس کے لیے مرحلہ وار عمومی رہنمائی۔'
                    : 'Practical, step-by-step guidance for registration, returns, payments and notices.'),
              ],
            ),
          ),
        ),
        for (final section in sections)
          Card(
            margin: const EdgeInsets.only(top: 10),
            child: ExpansionTile(
              leading: Icon(section.$2),
              initiallyExpanded: false,
              title: Text(section.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
              childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              children: [
                for (var i = 0; i < section.$3.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${i + 1}. ', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Expanded(child: Text(section.$3[i], textAlign: TextAlign.start)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(urdu
                ? 'اہم وضاحت: یہ ایپ ایک آزاد آف لائن پروٹوٹائپ ہے، BRA کا سرکاری نظام نہیں۔ یہاں محفوظ کردہ درخواستیں، ریٹرنز، چالان، ادائیگیاں اور نوٹس BRA کو ارسال یا تصدیق نہیں ہوتے۔ اصل قانونی تقاضوں، شرحوں اور آخری تاریخوں کے لیے نافذ قانون، قواعد اور BRA کے سرکاری ذرائع سے رجوع کریں۔'
                : 'Important: This is an independent offline prototype, not an official BRA system. Applications, returns, challans, payments and notice actions saved here are not transmitted to or verified by BRA. Confirm current legal requirements, rates and deadlines against the applicable law, rules and official BRA sources.'),
          ),
        ),
      ],
    );
  }
}
