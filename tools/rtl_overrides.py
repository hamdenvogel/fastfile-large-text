"""Hand-curated Arabic / Hebrew terms for tools/gen_rtl_i18n.py.

Keys are the exact English text of one segment (one line / one '|' part, without
leading/trailing blanks and WITHOUT the '&' accelerator marker: the generator
appends " (&X)" itself when the source had an accelerator). They win over machine
translation. Keep the list short: only terms where the machine output is wrong or
inconsistent for a UI (single words come back as verbs in the wrong form, with
vowel marks, or with the wrong sense, e.g. "Lines" -> strokes).
"""

# language names (native name of each language is used in its own list)
_NAMES_AR = {
    "Arabic": "العربية",
    "Hebrew": "العبرية",
    "Personal data":
        "البيانات الشخصية",
    "Personal data in %s: %s":
        "بيانات شخصية في %s: %s",
    "%s: %d. First and last line: %s. Masked sample: %s":
        "%s: %d. السطر الأول والأخير: %s. عينة مقنّعة: %s",
    "E-mail":
        "البريد الإلكتروني",
    "Card number":
        "رقم البطاقة",
    "Phone":
        "الهاتف",
    "Text files read: %d. Files with personal data: %d. Found: %s.":
        "الملفات النصية المقروءة: %d. الملفات التي تحتوي على بيانات شخصية: %d. عُثر على: %s.",
    "No e-mail, CPF, CNPJ, card number or phone was found in the %d text files read.":
        "لم يُعثر على بريد إلكتروني أو CPF أو CNPJ أو رقم بطاقة أو هاتف في الملفات النصية المقروءة (%d).",
    "The findings list the %d files with the most occurrences, out of %d.":
        "تعرض النتائج الملفات الأكثر تكرارًا: %d من أصل %d.",
    "Files not checked for personal data (binary, no access or count stopped): %d.":
        "ملفات لم تُفحص بحثًا عن البيانات الشخصية (ثنائية أو تعذر الوصول أو توقف العدّ): %d.",
    "looking for personal data in %s (file %d of %d)":
        "جارٍ البحث عن بيانات شخصية في %s (الملف %d من %d)",
    "Anonymize these values before sharing the file.":
        "أخفِ هوية هذه القيم قبل مشاركة الملف.",
    "CPF, CNPJ and card numbers count only with valid check digits, and phones only when formatted. Names and addresses are not counted.":
        "لا تُحسب أرقام CPF وCNPJ والبطاقات إلا إذا كانت أرقام التحقق صحيحة، ولا تُحسب الهواتف إلا إذا كانت منسقة. لا تُحسب الأسماء والعناوين.",
    "Compare folders":
        "مقارنة المجلدات",
    "Lists two folders side by side: extension, size and files only on one side. No AI. The first folder is the left side.":
        "يعرض مجلدين جنبًا إلى جنب: الامتداد والحجم والملفات الموجودة في جانب واحد فقط. بلا ذكاء اصطناعي. المجلد الأول هو الجانب الأيسر.",
    "Add exactly two folders to compare.":
        "أضف مجلدين بالضبط للمقارنة.",
    "Compare folders needs two folders. Remove files from the source list.":
        "مقارنة المجلدات تحتاج إلى مجلدين. أزل الملفات من قائمة المصادر.",
    "Folder comparison":
        "مقارنة المجلدات",
    "Left":
        "اليسار",
    "Right":
        "اليمين",
    "%s (%s): %d files, %d bytes":
        "%s (%s): %d ملفات، %d بايت",
    "Only on the left: %d. Only on the right: %d. Same size on both sides: %d. Different size: %d.":
        "في اليسار فقط: %d. في اليمين فقط: %d. الحجم نفسه في الجانبين: %d. حجم مختلف: %d.",
    "Extension, left files, left bytes, right files, right bytes":
        "الامتداد، ملفات اليسار، بايتات اليسار، ملفات اليمين، بايتات اليمين",
    "%s: left %d files, %d bytes; right %d files, %d bytes":
        "%s: اليسار %d ملفات، %d بايت؛ اليمين %d ملفات، %d بايت",
    "Only on the left":
        "في اليسار فقط",
    "Only on the right":
        "في اليمين فقط",
    "Same path, different size":
        "المسار نفسه، حجم مختلف",
    "none":
        "لا شيء",
    "Showing %d of %d.":
        "عرض %d من %d.",
    "The two folders have the same files and sizes.":
        "المجلدان يحتويان على الملفات والأحجام نفسها.",
    "Only on the left: %s":
        "في اليسار فقط: %s",
    "Only on the right: %s":
        "في اليمين فقط: %s",
    "Different size: %s":
        "حجم مختلف: %s",
    "This relative path is in the left folder and missing from the right folder.":
        "هذا المسار النسبي موجود في المجلد الأيسر وغير موجود في المجلد الأيمن.",
    "This relative path is in the right folder and missing from the left folder.":
        "هذا المسار النسبي موجود في المجلد الأيمن وغير موجود في المجلد الأيسر.",
    "Left: %d bytes. Right: %d bytes.":
        "اليسار: %d بايت. اليمين: %d بايت.",
    "Open the file to review it. This comparison does not change files.":
        "افتح الملف لمراجعته. هذه المقارنة لا تغيّر الملفات.",
    "%s: the file list was cut at MaxFiles=%d.":
        "%s: قُطعت قائمة الملفات عند MaxFiles=%d.",
    "%s: no files matched the current mask.":
        "%s: لا توجد ملفات تطابق القناع الحالي.",
    "%s  left %d bytes  right %d bytes":
        "%s  اليسار %d بايت  اليمين %d بايت",
    "Inventory only. This comparison does not use AI and does not change files.":
        "جرد فقط. هذه المقارنة لا تستخدم الذكاء الاصطناعي ولا تغيّر الملفات.",
    "Compares two folders side by side: extension, size and files only on one side. No AI.":
        "يقارن مجلدين جنبًا إلى جنب: الامتداد والحجم والملفات الموجودة في جانب واحد فقط. بلا ذكاء اصطناعي.",
    "Compare these two folders.":
        "قارن هذين المجلدين.",
    "Resume":
        "استئناف",
    "Runs only the specialists that did not finish. The request, sources, file list and finished results stay the same.":
        "يشغّل فقط المتخصصين الذين لم ينتهوا. يبقى الطلب والمصادر وقائمة الملفات والنتائج الجاهزة كما هي.",
    "Not finished: %s. Click Resume to run only what is missing.":
        "لم يكتمل: %s. انقر على استئناف لتشغيل ما ينقص فقط.",
    "Resuming: %s":
        "جارٍ الاستئناف: %s",
    "Resumed diagnosis. This part ran: %s. The file list, the counts and the other results come from the earlier part.":
        "تشخيص مستأنف. شغّل هذا الجزء: %s. قائمة الملفات والأعداد والنتائج الأخرى من الجزء السابق.",
    "If the diagnosis is stopped or a specialist fails, the Resume button runs only what is missing and keeps the finished results.":
        "إذا أُوقف التشخيص أو فشل أحد المتخصصين، يشغّل زر استئناف ما ينقص فقط ويحتفظ بالنتائج الجاهزة.",
    "Diagnose the structure, content and privacy of this folder.":
        "شخّص بنية هذا المجلد ومحتواه وخصوصيته.",
    "Files joined by key: %s (%s) = %s (%s)":
        "الملفات المربوطة بالمفتاح: %s (%s) = %s (%s)",
    "%s: %d row(s) read, %d without a match.":
        "%s: عدد الصفوف المقروءة %d، بلا تطابق %d.",
    "Note: some keys repeat in both files, so rows multiply and totals may count the same row more than once.":
        "ملاحظة: تتكرر بعض المفاتيح في الملفين، لذلك تتضاعف الصفوف وقد تحسب المجاميع الصف نفسه أكثر من مرة.",
    "Preview only: the result of the join was not saved to any file.":
        "معاينة فقط: لم تُحفظ نتيجة الربط في أي ملف.",
    "Joins two CSV files by a key column with SQL and shows a preview; nothing is saved.":
        "يربط ملفي CSV بعمود مفتاح باستخدام SQL ويعرض معاينة؛ لا يُحفظ أي شيء.",
    "Join clientes.csv and vendas.csv by customer id and show the total per customer.":
        "اربط clientes.csv و vendas.csv بمعرّف العميل واعرض المجموع لكل عميل.",
}
_NAMES_HE = {
    "Arabic": "ערבית",
    "Hebrew": "עברית",
    "Personal data":
        "נתונים אישיים",
    "Personal data in %s: %s":
        "נתונים אישיים ב-%s: %s",
    "%s: %d. First and last line: %s. Masked sample: %s":
        "%s: %d. שורה ראשונה ואחרונה: %s. דוגמה ממוסכת: %s",
    "E-mail":
        "דוא\"ל",
    "Card number":
        "מספר כרטיס",
    "Phone":
        "טלפון",
    "Text files read: %d. Files with personal data: %d. Found: %s.":
        "קובצי טקסט שנקראו: %d. קבצים עם נתונים אישיים: %d. נמצאו: %s.",
    "No e-mail, CPF, CNPJ, card number or phone was found in the %d text files read.":
        "לא נמצאו דוא\"ל, CPF, CNPJ, מספר כרטיס או טלפון ב-%d קובצי הטקסט שנקראו.",
    "The findings list the %d files with the most occurrences, out of %d.":
        "הממצאים מציגים את הקבצים עם מספר המופעים הגבוה ביותר: %d מתוך %d.",
    "Files not checked for personal data (binary, no access or count stopped): %d.":
        "קבצים שלא נבדקו לאיתור נתונים אישיים (בינארי, אין גישה או שהספירה נעצרה): %d.",
    "looking for personal data in %s (file %d of %d)":
        "מחפש נתונים אישיים ב-%s (קובץ %d מתוך %d)",
    "Anonymize these values before sharing the file.":
        "יש להסתיר את זהות הערכים האלה לפני שיתוף הקובץ.",
    "CPF, CNPJ and card numbers count only with valid check digits, and phones only when formatted. Names and addresses are not counted.":
        "CPF, CNPJ ומספרי כרטיס נספרים רק עם ספרות ביקורת תקינות, וטלפונים רק כשהם מעוצבים. שמות וכתובות אינם נספרים.",
    "Compare folders":
        "השוואת תיקיות",
    "Lists two folders side by side: extension, size and files only on one side. No AI. The first folder is the left side.":
        "מציג שתי תיקיות זו לצד זו: סיומת, גודל וקבצים שנמצאים רק בצד אחד. בלי בינה מלאכותית. התיקייה הראשונה היא הצד השמאלי.",
    "Add exactly two folders to compare.":
        "הוסיפו בדיוק שתי תיקיות להשוואה.",
    "Compare folders needs two folders. Remove files from the source list.":
        "השוואת תיקיות דורשת שתי תיקיות. הסירו קבצים מרשימת המקורות.",
    "Folder comparison":
        "השוואת תיקיות",
    "Left":
        "שמאל",
    "Right":
        "ימין",
    "%s (%s): %d files, %d bytes":
        "%s (%s): %d קבצים, %d בתים",
    "Only on the left: %d. Only on the right: %d. Same size on both sides: %d. Different size: %d.":
        "רק בשמאל: %d. רק בימין: %d. אותו גודל בשני הצדדים: %d. גודל שונה: %d.",
    "Extension, left files, left bytes, right files, right bytes":
        "סיומת, קבצים בשמאל, בתים בשמאל, קבצים בימין, בתים בימין",
    "%s: left %d files, %d bytes; right %d files, %d bytes":
        "%s: שמאל %d קבצים, %d בתים; ימין %d קבצים, %d בתים",
    "Only on the left":
        "רק בשמאל",
    "Only on the right":
        "רק בימין",
    "Same path, different size":
        "אותו נתיב, גודל שונה",
    "none":
        "אין",
    "Showing %d of %d.":
        "מוצגים %d מתוך %d.",
    "The two folders have the same files and sizes.":
        "לשתי התיקיות אותם קבצים ואותם גדלים.",
    "Only on the left: %s":
        "רק בשמאל: %s",
    "Only on the right: %s":
        "רק בימין: %s",
    "Different size: %s":
        "גודל שונה: %s",
    "This relative path is in the left folder and missing from the right folder.":
        "הנתיב היחסי הזה נמצא בתיקייה השמאלית וחסר בתיקייה הימנית.",
    "This relative path is in the right folder and missing from the left folder.":
        "הנתיב היחסי הזה נמצא בתיקייה הימנית וחסר בתיקייה השמאלית.",
    "Left: %d bytes. Right: %d bytes.":
        "שמאל: %d בתים. ימין: %d בתים.",
    "Open the file to review it. This comparison does not change files.":
        "פתחו את הקובץ כדי לבדוק אותו. ההשוואה הזו אינה משנה קבצים.",
    "%s: the file list was cut at MaxFiles=%d.":
        "%s: רשימת הקבצים נחתכה ב-MaxFiles=%d.",
    "%s: no files matched the current mask.":
        "%s: אף קובץ לא תאם למסכה הנוכחית.",
    "%s  left %d bytes  right %d bytes":
        "%s  שמאל %d בתים  ימין %d בתים",
    "Inventory only. This comparison does not use AI and does not change files.":
        "מלאי בלבד. ההשוואה הזו אינה משתמשת בבינה מלאכותית ואינה משנה קבצים.",
    "Compares two folders side by side: extension, size and files only on one side. No AI.":
        "משווה שתי תיקיות זו לצד זו: סיומת, גודל וקבצים שנמצאים רק בצד אחד. בלי בינה מלאכותית.",
    "Compare these two folders.":
        "השוו את שתי התיקיות האלה.",
    "Resume":
        "המשך",
    "Runs only the specialists that did not finish. The request, sources, file list and finished results stay the same.":
        "מריץ רק את המומחים שלא סיימו. הבקשה, המקורות, רשימת הקבצים והתוצאות המוכנות נשארים ללא שינוי.",
    "Not finished: %s. Click Resume to run only what is missing.":
        "לא הסתיים: %s. לחצו על המשך כדי להריץ רק את מה שחסר.",
    "Resuming: %s":
        "ממשיך: %s",
    "Resumed diagnosis. This part ran: %s. The file list, the counts and the other results come from the earlier part.":
        "אבחון שהומשך. בחלק זה הורץ: %s. רשימת הקבצים, הספירות ושאר התוצאות הן מהחלק הקודם.",
    "If the diagnosis is stopped or a specialist fails, the Resume button runs only what is missing and keeps the finished results.":
        "אם האבחון נעצר או שמומחה נכשל, הלחצן המשך מריץ רק את מה שחסר ושומר את התוצאות המוכנות.",
    "Diagnose the structure, content and privacy of this folder.":
        "אבחנו את המבנה, התוכן והפרטיות של תיקייה זו.",
    "Files joined by key: %s (%s) = %s (%s)":
        "קבצים שצורפו לפי מפתח: %s (%s) = %s (%s)",
    "%s: %d row(s) read, %d without a match.":
        "%s: נקראו %d שורות, %d ללא התאמה.",
    "Note: some keys repeat in both files, so rows multiply and totals may count the same row more than once.":
        "הערה: יש מפתחות שחוזרים בשני הקבצים, ולכן השורות מוכפלות והסכומים עלולים לספור את אותה שורה יותר מפעם אחת.",
    "Preview only: the result of the join was not saved to any file.":
        "תצוגה מקדימה בלבד: תוצאת הצירוף לא נשמרה באף קובץ.",
    "Joins two CSV files by a key column with SQL and shows a preview; nothing is saved.":
        "מצרף שני קובצי CSV לפי עמודת מפתח באמצעות SQL ומציג תצוגה מקדימה; דבר אינו נשמר.",
    "Join clientes.csv and vendas.csv by customer id and show the total per customer.":
        "צרפו את clientes.csv ואת vendas.csv לפי מזהה הלקוח והציגו את הסכום לכל לקוח.",
}

_AR = {
    "OK": "موافق",
    "Cancel": "إلغاء",
    "Close": "إغلاق",
    "Yes": "نعم",
    "No": "لا",
    "Open": "فتح",
    "Open file": "فتح ملف",
    "Open folder": "فتح مجلد",
    "Save": "حفظ",
    "Edit": "تحرير",
    "View": "عرض",
    "Help": "مساعدة",
    "File": "ملف",
    "Folder": "مجلد",
    "Search": "بحث",
    "Find": "بحث",
    "Find...": "بحث...",
    "Find Next": "بحث عن التالي",
    "Replace": "استبدال",
    "Replace All": "استبدال الكل",
    "Delete": "حذف",
    "Remove": "إزالة",
    "Remove all": "إزالة الكل",
    "Copy": "نسخ",
    "Copy path": "نسخ المسار",
    "Copy paths": "نسخ المسارات",
    "Clear": "مسح",
    "Clear all": "مسح الكل",
    "Hide list": "إخفاء القائمة",
    "Show list": "إظهار القائمة",
    "Select": "تحديد",
    "Select all": "تحديد الكل",
    "Generated source written in %s": "المصدر المُنشأ مكتوب بلغة %s",
    "Adjust indent": "ضبط المسافة البادئة",
    "Indentation adjusted.": "تم ضبط المسافة البادئة.",
    "Indentation already looks fine.": "المسافة البادئة تبدو جيدة بالفعل.",
    "1) Choose the source file  2) Set how many parts  3) Optional header/footer  4) Confirm":
        "1) اختر الملف المصدر  2) حدد عدد الأجزاء  3) رأس/تذييل اختياري  4) أكّد",
    "Source & parts": "المصدر والأجزاء",
    "Header & footer (optional)": "الرأس والتذييل (اختياري)",
    "Undo": "تراجع",
    "Redo": "إعادة",
    "Apply": "تطبيق",
    "Export": "تصدير",
    "Export...": "تصدير...",
    "Merge": "دمج",
    "Merge lines": "دمج الأسطر",
    "Merge files": "دمج الملفات",
    "Split": "تقسيم",
    "Split Files": "تقسيم الملفات",
    "Exit": "خروج",
    "Stop": "إيقاف",
    "Continue": "متابعة",
    "Continue?": "هل تريد المتابعة؟",
    "Back": "رجوع",
    "Send": "إرسال",
    "Retry": "إعادة المحاولة",
    "Hide": "إخفاء",
    "Show more": "عرض المزيد",
    "Options": "خيارات",
    "Tools": "أدوات",
    "Details": "التفاصيل",
    "Details:": "التفاصيل:",
    "Read": "قراءة",
    "Write": "كتابة",
    "Line": "سطر",
    "Lines": "الأسطر",
    "Line %s": "السطر %s",
    "Line: %d": "السطر: %d",
    "Line:": "السطر:",
    "Words": "الكلمات",
    "Text": "نص",
    "Tab": "علامة تبويب",
    "Space": "مسافة",
    "Size": "الحجم",
    "Recent": "الأخيرة",
    "None": "لا شيء",
    "All": "الكل",
    "Default": "افتراضي",
    "Automatic": "تلقائي",
    "Modified": "تاريخ التعديل",
    "Created": "تاريخ الإنشاء",
    "Accessed": "تاريخ الوصول",
    "Attributes": "السمات",
    "Original": "الأصل",
    "Before": "قبل",
    "After": "بعد",
    "Output": "المخرجات",
    "Output:": "المخرجات:",
    "Error": "خطأ",
    "Warning": "تحذير",
    "Information": "معلومات",
    "Confirmation": "تأكيد",
    "About": "حول",
    "About FastFile": "حول FastFile",
    "Appearance": "المظهر",
    "Bookmarks": "الإشارات المرجعية",
    "Encoding": "الترميز",
    "Line endings": "نهايات الأسطر",
    "Word wrap": "التفاف الكلمات",
    "Whole word": "كلمة كاملة",
    "Match case": "مطابقة حالة الأحرف",
    "Case sensitive search?": "هل البحث حساس لحالة الأحرف؟",
    "Not found": "غير موجود",
    "Text not found.": "لم يُعثر على النص.",
    "Cancelled": "تم الإلغاء",
    "Cancelled.": "تم الإلغاء.",
    "Done.": "تم.",
    "Ready.": "جاهز.",
    "Copied!": "تم النسخ!",
    "Nothing to copy.": "لا يوجد ما يمكن نسخه.",
    "Loading...": "جارٍ التحميل...",
    "Reading file...": "جارٍ قراءة الملف...",
    "Saving file...": "جارٍ حفظ الملف...",
    "Properties": "الخصائص",
    "Add folder...": "إضافة مجلد...",
    "Add folders": "إضافة مجلدات",
    "Add files...": "إضافة ملفات...",
    "Include subfolders": "تضمين المجلدات الفرعية",
    "Go to line...": "الانتقال إلى سطر...",
    "Previous page": "الصفحة السابقة",
    "Next page": "الصفحة التالية",
    "Last page": "الصفحة الأخيرة",
    "Filter": "تصفية",
    "Filter / Grep": "تصفية / Grep",
    "Ask AI": "اسأل الذكاء الاصطناعي",
    "AI agent": "وكيل الذكاء الاصطناعي",
    "AI Assistant": "مساعد الذكاء الاصطناعي",
    "Fix with AI": "إصلاح بالذكاء الاصطناعي",
    "Generate with AI": "إنشاء بالذكاء الاصطناعي",
    "Version History": "سجل الإصدارات",
    "Compare / merge": "مقارنة / دمج",
    "Anonymize data": "إخفاء هوية البيانات",
    "Anonymize": "إخفاء الهوية",
    "Equal parts": "أجزاء متساوية",
    "Extract parts": "استخراج الأجزاء",
    "Delete Lines": "حذف الأسطر",
    "Insert line before": "إدراج سطر قبل",
    "Insert line after": "إدراج سطر بعد",
    "Select folder": "تحديد مجلد",
    "Select skin": "اختيار المظهر",
    "Random Skin": "مظهر عشوائي",
    "Total lines:": "إجمالي الأسطر:",
    "First": "الأول",
    "Last": "الأخير",
    "Bookmarks": "الإشارات المرجعية",
    "Page up": "صفحة لأعلى",
    "Page down": "صفحة لأسفل",
    "Go to line": "الانتقال إلى سطر",
    "Go to the first line (Ctrl+Home)": "الانتقال إلى السطر الأول (Ctrl+Home)",
    "Go to the last line (Ctrl+End)": "الانتقال إلى السطر الأخير (Ctrl+End)",
    "Go up one page (Page Up)": "الانتقال صفحة واحدة لأعلى (Page Up)",
    "Go down one page (Page Down)": "الانتقال صفحة واحدة لأسفل (Page Down)",
    "Go to a specific line number (Ctrl+G)": "الانتقال إلى رقم سطر محدد (Ctrl+G)",
    "Show or hide Find (Occurrences)": "إظهار أو إخفاء البحث (التطابقات)",
    "Show or hide Filter / Grep": "إظهار أو إخفاء التصفية / Grep",
    "Show or hide Bookmarks": "إظهار أو إخفاء الإشارات المرجعية",
    "Preparing search tools...": "جارٍ تجهيز أدوات البحث...",
    "Collapse": "طي",
    "Expand": "توسيع",
    "Export or copy the matches on this page, or all matches": "تصدير أو نسخ نتائج هذه الصفحة، أو جميع النتائج",
    "Export this page (%d matches)...": "تصدير هذه الصفحة (%d نتيجة)...",
    "Export all matches (%d)...": "تصدير جميع النتائج (%d)...",
    "Copy this page (%d matches)": "نسخ هذه الصفحة (%d نتيجة)",
    "Copy all matches (%d)": "نسخ جميع النتائج (%d)",
    "English": "الإنجليزية",
    "Portuguese (Brazil)": "البرتغالية (البرازيل)",
    "Spanish": "الإسبانية",
    "French": "الفرنسية",
    "German": "الألمانية",
    "Italian": "الإيطالية",
    "Greek": "اليونانية",
    "Max files listed": "الحد الأقصى للملفات المدرجة",
    "Lines per read": "الأسطر في كل قراءة",
    "Search hits per search": "نتائج البحث في كل بحث",
    "A large file is sampled: each read sends at most this many lines, each search at most this many hits. The whole file is never sent to the AI. These limits apply to the AI agent and the AI diagnosis.":
        "يُؤخذ عيّنة من الملف الكبير: كل قراءة ترسل هذا العدد من الأسطر كحد أقصى، وكل بحث هذا العدد من النتائج كحد أقصى. لا يُرسل الملف بالكامل إلى الذكاء الاصطناعي أبدًا. تسري هذه الحدود على وكيل الذكاء الاصطناعي وتشخيص الذكاء الاصطناعي.",
    "Lines in %s: %d with ERROR, %d with WARN":
        "الأسطر في %s: %d تحتوي على ERROR و%d تحتوي على WARN",
    "Lines with ERROR or FATAL: %d. First and last: %s.":
        "الأسطر التي تحتوي على ERROR أو FATAL: %d. الأول والأخير: %s.",
    "Lines with only WARN or WARNING: %d. First and last: %s.":
        "الأسطر التي تحتوي على WARN أو WARNING فقط: %d. الأول والأخير: %s.",
    "Highest concentration: %d in lines %s.":
        "أعلى تركّز: %d في الأسطر %s.",
    "To see only these lines, filter the file with: %s":
        "لعرض هذه الأسطر فقط، رشّح الملف باستخدام: %s",
    "%s: the count was stopped at your request. The counts cover only the first %d lines.":
        "%s: توقف العدّ بناءً على طلبك. تشمل الأعداد أول %d من الأسطر فقط.",
    "Log files not read (count stopped or no access): %d.":
        "ملفات السجل التي لم تُقرأ (توقف العدّ أو تعذر الوصول): %d.",
    "Log severity":
        "خطورة السجلات",
    "Log files read: %d. Lines with ERROR or FATAL: %d. Lines with only WARN or WARNING: %d.":
        "ملفات السجل المقروءة: %d. الأسطر التي تحتوي على ERROR أو FATAL: %d. الأسطر التي تحتوي على WARN أو WARNING فقط: %d.",
    "The findings list the %d log files with the most occurrences, out of %d.":
        "تعرض النتائج ملفات السجل الأكثر تكرارًا: %d من أصل %d.",
    "counting ERROR and WARN in %s (file %d of %d)":
        "جارٍ عدّ ERROR وWARN في %s (الملف %d من %d)",
    "Filter lines":
        "ترشيح الأسطر",
    "Opens the file of the selected log finding and applies the suggested filter. The file is not changed.":
        "يفتح ملف نتيجة السجل المحددة ويطبق المرشح المقترح. لا يتغير الملف.",
    "Applying the filter to %s: %s":
        "جارٍ تطبيق المرشح على %s: %s",
    "Counts the lines with ERROR and WARN in log files, shows where they are most concentrated and suggests a filter. The count is made on this computer.":
        "يعدّ الأسطر التي تحتوي على ERROR وWARN في ملفات السجل، ويُظهر أين تتركز أكثر، ويقترح مرشحًا. يجري العدّ على هذا الكمبيوتر.",
    "In these logs, which files have the most errors, and in which lines?":
        "في هذه السجلات، ما الملفات التي تحتوي على أكبر عدد من الأخطاء، وفي أي أسطر؟",
    "Use partial count":
        "استخدام العدّ الجزئي",
    "Stops the current count and continues the diagnosis with what was already read. The report says how far it went.":
        "يوقف العدّ الحالي ويتابع التشخيص بما قُرئ حتى الآن. يذكر التقرير إلى أين وصل.",
    "%s: a line longer than %d bytes was cut. The rest of that line was not read.":
        "%s: تم قطع سطر أطول من %d بايت. لم يُقرأ باقي ذلك السطر.",
    "The first line is data, not a header: the columns are c1, c2, c3... by position.":
        "السطر الأول بيانات وليس رأسًا: الأعمدة هي c1 وc2 وc3... حسب الموضع.",
    "Web server access log recognized. Columns: %s.":
        "تم التعرف على سجل وصول لخادم ويب. الأعمدة: %s.",
    "%d line(s) do not follow the log format; their columns are empty.":
        "عدد الأسطر التي لا تتبع تنسيق السجل: %d؛ وأعمدتها فارغة.",
    "A line longer than %d bytes was cut. The SQL result may miss data on that line.":
        "تم قطع سطر أطول من %d بايت. قد تغفل نتيجة SQL بيانات ذلك السطر.",
    "A line longer than %d bytes was cut. The counts skip the unread rest of that line.":
        "تم قطع سطر أطول من %d بايت. تتجاهل الأعداد الجزء غير المقروء من ذلك السطر.",
}

_HE = {
    "OK": "אישור",
    "Cancel": "ביטול",
    "Close": "סגירה",
    "Yes": "כן",
    "No": "לא",
    "Open": "פתיחה",
    "Open file": "פתיחת קובץ",
    "Open folder": "פתיחת תיקייה",
    "Save": "שמירה",
    "Edit": "עריכה",
    "View": "תצוגה",
    "Help": "עזרה",
    "File": "קובץ",
    "Folder": "תיקייה",
    "Search": "חיפוש",
    "Find": "חיפוש",
    "Find...": "חיפוש...",
    "Find Next": "חפש את הבא",
    "Replace": "החלפה",
    "Replace All": "החלף הכול",
    "Delete": "מחיקה",
    "Remove": "הסרה",
    "Remove all": "הסר הכול",
    "Copy": "העתקה",
    "Copy path": "העתקת נתיב",
    "Copy paths": "העתקת נתיבים",
    "Clear": "ניקוי",
    "Clear all": "נקה הכול",
    "Hide list": "הסתר רשימה",
    "Show list": "הצג רשימה",
    "Select": "בחירה",
    "Select all": "בחר הכול",
    "Generated source written in %s": "מקור שנוצר שנכתב ב-%s",
    "Adjust indent": "התאם הזחה",
    "Indentation adjusted.": "ההזחה הותאמה.",
    "Indentation already looks fine.": "ההזחה כבר נראית תקינה.",
    "1) Choose the source file  2) Set how many parts  3) Optional header/footer  4) Confirm":
        "1) בחר את קובץ המקור  2) הגדר כמה חלקים  3) כותרת/כותרת תחתונה אופציונלית  4) אשר",
    "Source & parts": "מקור וחלקים",
    "Header & footer (optional)": "כותרת עליונה ותחתונה (אופציונלי)",
    "Undo": "ביטול פעולה",
    "Redo": "ביצוע חוזר",
    "Apply": "החלה",
    "Export": "ייצוא",
    "Export...": "ייצוא...",
    "Merge": "מיזוג",
    "Merge lines": "מיזוג שורות",
    "Merge files": "מיזוג קבצים",
    "Split": "פיצול",
    "Split Files": "פיצול קבצים",
    "Exit": "יציאה",
    "Stop": "עצירה",
    "Continue": "המשך",
    "Continue?": "להמשיך?",
    "Back": "חזרה",
    "Send": "שליחה",
    "Retry": "נסה שוב",
    "Hide": "הסתרה",
    "Show more": "הצג עוד",
    "Options": "אפשרויות",
    "Tools": "כלים",
    "Details": "פרטים",
    "Details:": "פרטים:",
    "Read": "קריאה",
    "Write": "כתיבה",
    "Line": "שורה",
    "Lines": "שורות",
    "Line %s": "שורה %s",
    "Line: %d": "שורה: %d",
    "Line:": "שורה:",
    "Words": "מילים",
    "Text": "טקסט",
    "Tab": "לשונית",
    "Space": "רווח",
    "Size": "גודל",
    "Recent": "אחרונים",
    "None": "ללא",
    "All": "הכול",
    "Default": "ברירת מחדל",
    "Automatic": "אוטומטי",
    "Modified": "תאריך שינוי",
    "Created": "תאריך יצירה",
    "Accessed": "תאריך גישה",
    "Attributes": "מאפיינים",
    "Original": "מקור",
    "Before": "לפני",
    "After": "אחרי",
    "Output": "פלט",
    "Output:": "פלט:",
    "Error": "שגיאה",
    "Warning": "אזהרה",
    "Information": "מידע",
    "Confirmation": "אישור",
    "About": "אודות",
    "About FastFile": "אודות FastFile",
    "Appearance": "מראה",
    "Bookmarks": "סימניות",
    "Encoding": "קידוד",
    "Line endings": "סופי שורות",
    "Word wrap": "גלישת מילים",
    "Whole word": "מילה שלמה",
    "Match case": "התאמת רישיות",
    "Case sensitive search?": "חיפוש תלוי רישיות?",
    "Not found": "לא נמצא",
    "Text not found.": "הטקסט לא נמצא.",
    "Cancelled": "בוטל",
    "Cancelled.": "בוטל.",
    "Done.": "בוצע.",
    "Ready.": "מוכן.",
    "Copied!": "הועתק!",
    "Nothing to copy.": "אין מה להעתיק.",
    "Loading...": "טוען...",
    "Reading file...": "קורא קובץ...",
    "Saving file...": "שומר קובץ...",
    "Properties": "מאפיינים",
    "Add folder...": "הוספת תיקייה...",
    "Add folders": "הוספת תיקיות",
    "Add files...": "הוספת קבצים...",
    "Include subfolders": "כולל תת-תיקיות",
    "Go to line...": "מעבר לשורה...",
    "Previous page": "הדף הקודם",
    "Next page": "הדף הבא",
    "Last page": "הדף האחרון",
    "Filter": "סינון",
    "Filter / Grep": "סינון / Grep",
    "Ask AI": "שאל את הבינה המלאכותית",
    "AI agent": "סוכן בינה מלאכותית",
    "AI Assistant": "עוזר בינה מלאכותית",
    "Fix with AI": "תיקון בעזרת בינה מלאכותית",
    "Generate with AI": "יצירה בעזרת בינה מלאכותית",
    "Version History": "היסטוריית גרסאות",
    "Compare / merge": "השוואה / מיזוג",
    "Anonymize data": "הסתרת זהות הנתונים",
    "Anonymize": "הסתרת זהות",
    "Equal parts": "חלקים שווים",
    "Extract parts": "חילוץ חלקים",
    "Delete Lines": "מחיקת שורות",
    "Insert line before": "הוספת שורה לפני",
    "Insert line after": "הוספת שורה אחרי",
    "Select folder": "בחירת תיקייה",
    "Select skin": "בחירת עיצוב",
    "Random Skin": "עיצוב אקראי",
    "Total lines:": "סך כל השורות:",
    "First": "ראשון",
    "Last": "אחרון",
    "Bookmarks": "סימניות",
    "Page up": "עמוד למעלה",
    "Page down": "עמוד למטה",
    "Go to line": "מעבר לשורה",
    "Go to the first line (Ctrl+Home)": "מעבר לשורה הראשונה (Ctrl+Home)",
    "Go to the last line (Ctrl+End)": "מעבר לשורה האחרונה (Ctrl+End)",
    "Go up one page (Page Up)": "מעבר עמוד אחד למעלה (Page Up)",
    "Go down one page (Page Down)": "מעבר עמוד אחד למטה (Page Down)",
    "Go to a specific line number (Ctrl+G)": "מעבר למספר שורה מסוים (Ctrl+G)",
    "Show or hide Find (Occurrences)": "הצגה או הסתרה של חיפוש (מופעים)",
    "Show or hide Filter / Grep": "הצגה או הסתרה של סינון / Grep",
    "Show or hide Bookmarks": "הצגה או הסתרה של סימניות",
    "Preparing search tools...": "מכין את כלי החיפוש...",
    "Collapse": "כיווץ",
    "Expand": "הרחבה",
    "Export or copy the matches on this page, or all matches": "ייצוא או העתקה של התוצאות בעמוד זה, או של כל התוצאות",
    "Export this page (%d matches)...": "ייצוא עמוד זה (%d תוצאות)...",
    "Export all matches (%d)...": "ייצוא כל התוצאות (%d)...",
    "Copy this page (%d matches)": "העתקת עמוד זה (%d תוצאות)",
    "Copy all matches (%d)": "העתקת כל התוצאות (%d)",
    "English": "אנגלית",
    "Portuguese (Brazil)": "פורטוגזית (ברזיל)",
    "Spanish": "ספרדית",
    "French": "צרפתית",
    "German": "גרמנית",
    "Italian": "איטלקית",
    "Greek": "יוונית",
    "Max files listed": "מספר קבצים מרבי ברשימה",
    "Lines per read": "שורות בכל קריאה",
    "Search hits per search": "תוצאות בכל חיפוש",
    "A large file is sampled: each read sends at most this many lines, each search at most this many hits. The whole file is never sent to the AI. These limits apply to the AI agent and the AI diagnosis.":
        "קובץ גדול נדגם: כל קריאה שולחת לכל היותר מספר שורות זה, וכל חיפוש לכל היותר מספר תוצאות זה. הקובץ כולו לעולם אינו נשלח ל-AI. מגבלות אלה חלות על סוכן ה-AI ועל אבחון ה-AI.",
    "Lines in %s: %d with ERROR, %d with WARN":
        "שורות ב-%s: %d עם ERROR, %d עם WARN",
    "Lines with ERROR or FATAL: %d. First and last: %s.":
        "שורות עם ERROR או FATAL: %d. ראשונה ואחרונה: %s.",
    "Lines with only WARN or WARNING: %d. First and last: %s.":
        "שורות עם WARN או WARNING בלבד: %d. ראשונה ואחרונה: %s.",
    "Highest concentration: %d in lines %s.":
        "הריכוז הגבוה ביותר: %d בשורות %s.",
    "To see only these lines, filter the file with: %s":
        "כדי לראות רק את השורות האלה, סננו את הקובץ באמצעות: %s",
    "%s: the count was stopped at your request. The counts cover only the first %d lines.":
        "%s: הספירה נעצרה לבקשתך. הספירות מכסות רק את %d השורות הראשונות.",
    "Log files not read (count stopped or no access): %d.":
        "קובצי יומן שלא נקראו (הספירה נעצרה או אין גישה): %d.",
    "Log severity":
        "חומרת היומנים",
    "Log files read: %d. Lines with ERROR or FATAL: %d. Lines with only WARN or WARNING: %d.":
        "קובצי יומן שנקראו: %d. שורות עם ERROR או FATAL: %d. שורות עם WARN או WARNING בלבד: %d.",
    "The findings list the %d log files with the most occurrences, out of %d.":
        "הממצאים מציגים את קובצי היומן עם מספר המופעים הגבוה ביותר: %d מתוך %d.",
    "counting ERROR and WARN in %s (file %d of %d)":
        "סופר ERROR ו-WARN ב-%s (קובץ %d מתוך %d)",
    "Filter lines":
        "סינון שורות",
    "Opens the file of the selected log finding and applies the suggested filter. The file is not changed.":
        "פותח את הקובץ של ממצא היומן שנבחר ומחיל את המסנן המוצע. הקובץ אינו משתנה.",
    "Applying the filter to %s: %s":
        "מחיל את המסנן על %s: %s",
    "Counts the lines with ERROR and WARN in log files, shows where they are most concentrated and suggests a filter. The count is made on this computer.":
        "סופר את השורות עם ERROR ו-WARN בקובצי יומן, מראה היכן הן מרוכזות ביותר ומציע מסנן. הספירה נעשית במחשב זה.",
    "In these logs, which files have the most errors, and in which lines?":
        "ביומנים האלה, באילו קבצים יש הכי הרבה שגיאות, ובאילו שורות?",
}

_AR.update({
    "OFF": "إيقاف",
    "PAUSED": "متوقف مؤقتًا",
    "ANONYMIZED": "تم إخفاء الهوية",
    "TAB": "TAB",
    "Name && Location": "الاسم والموقع",
    "Date && Time": "التاريخ والوقت",
    "Size && Attributes": "الحجم والسمات",
    (
        "RECENT UPDATES (v3.0.5.255 – v3.0.5.261)\r\n"
        "---------------------------------------------------------------\r\n"
        "  The interface now has 22 languages, including Hindi, Russian, Korean,\r\n"
        "    Dutch, Turkish and Ukrainian. Hindi uses a left-to-right layout.\r\n"
        "  Equal-parts processing reads memory-mapped chunks without loading\r\n"
        "    the whole file; the split tab stays open when it finishes.\r\n"
        "  After reading a file, the next-steps guide suggests useful actions.\r\n"
        "    Reopen it in Preferences or turn it off there.\r\n"
        "  The editing context menu and session-history wording were localized.\r\n"
        "  The guide and Preferences were redesigned; the guide initializes\r\n"
        "    without flicker or interrupting file reading.\r\n"
    ): (
        "التحديثات الأخيرة (v3.0.5.255 – v3.0.5.261)\r\n"
        "---------------------------------------------------------------\r\n"
        "  أصبحت الواجهة متاحة بـ 22 لغة، منها الهندية والروسية والكورية،\r\n"
        "    والهولندية والتركية والأوكرانية. تستخدم الهندية تخطيطًا من اليسار إلى اليمين.\r\n"
        "  تعالج عملية التقسيم إلى أجزاء متساوية كتل MMF دون تحميل الملف بالكامل؛\r\n"
        "    وتظل علامة تبويب التقسيم مفتوحة عند الانتهاء.\r\n"
        "  بعد قراءة الملف، يقترح دليل الخطوات التالية إجراءات مفيدة.\r\n"
        "    يمكن إعادة فتحه أو تعطيله من التفضيلات.\r\n"
        "  تمت ترجمة قائمة سياق المحرر ومصطلحات محفوظات الجلسة.\r\n"
        "  أُعيد تصميم الدليل والتفضيلات؛ ويبدأ الدليل دون وميض\r\n"
        "    أو مقاطعة قراءة الملف.\r\n"
    ),
    "Next step": "الخطوة التالية",
    "Show the next-step guide.": "إظهار دليل الخطوة التالية.",
    (
        "RECENT UPDATES (v3.0.5.262 – v3.0.5.265)\r\n"
        "---------------------------------------------------------------\r\n"
        "  Thai, Greek, Norwegian, Swedish, Danish and Icelandic bring\r\n"
        "    the interface to 28 languages. All six read left to right.\r\n"
        "  Next steps follow the current activity, such as find, filter,\r\n"
        "    split, merge or read, instead of one fixed list.\r\n"
        "  Each activity offers more follow-up actions.\r\n"
        "  A button to the left of Copy reopens the next-steps guide.\r\n"
    ): (
        "التحديثات الأخيرة (v3.0.5.262 – v3.0.5.265)\r\n"
        "---------------------------------------------------------------\r\n"
        "  التايلاندية واليونانية والنرويجية والسويدية والدنماركية والأيسلندية ترفع\r\n"
        "    الواجهة إلى 28 لغة. والست تقرأ من اليسار إلى اليمين.\r\n"
        "  الخطوات التالية تتبع النشاط الحالي، مثل البحث والتصفية\r\n"
        "    والتقسيم والدمج أو القراءة، بدلا من قائمة ثابتة واحدة.\r\n"
        "  كل نشاط يقدم المزيد من الإجراءات التالية.\r\n"
        "  زر على يسار نسخ يعيد فتح دليل الخطوات التالية.\r\n"
    ),
    (
        "RECENT UPDATES (v3.0.5.266 – v3.0.5.268)\r\n"
        "---------------------------------------------------------------\r\n"
        "  The next-steps guide is shorter, so the file list stays visible.\r\n"
        "  A Read icon sits inside the file path field, left of the clear X.\r\n"
        "  It uses the same glyph as Read on the toolbar and loads that path.\r\n"
    ): (
        "التحديثات الأخيرة (v3.0.5.266 – v3.0.5.268)\r\n"
        "---------------------------------------------------------------\r\n"
        "  دليل الخطوات التالية أقصر، فتبقى قائمة الملف ظاهرة.\r\n"
        "  أيقونة قراءة داخل حقل المسار، إلى يسار علامة X للمسح.\r\n"
        "  تستخدم نفس رسم قراءة في شريط الأدوات وتحمّل ذلك المسار.\r\n"
    ),
    (
        "RECENT UPDATES (v3.0.5.270 – v3.0.5.274)\r\n"
        "---------------------------------------------------------------\r\n"
        "  Find, Filter and Bookmarks stack as an accordion with a loading cover.\r\n"
        "  F3 / Shift+F3 no longer flash that cover when Find is already open.\r\n"
        "  While a search panel is open, overflowing list tools move into More.\r\n"
        "  Confirmation dialogs stay clickable in right-to-left mode.\r\n"
        "  After Last, First and page buttons keep working; the page status\r\n"
        "    follows the UI language.\r\n"
    ): (
        "التحديثات الأخيرة (v3.0.5.270 – v3.0.5.274)\r\n"
        "---------------------------------------------------------------\r\n"
        "  البحث والتصفية والإشارات المرجعية تتكدس كأكورديون مع غطاء تحميل.\r\n"
        "  F3 / Shift+F3 لم تعد تومض ذلك الغطاء عندما يكون البحث مفتوحًا بالفعل.\r\n"
        "  أثناء فتح لوحة بحث، تنتقل أدوات القائمة الفائضة إلى المزيد.\r\n"
        "  تظل حوارات التأكيد قابلة للنقر في وضع اليمين إلى اليسار.\r\n"
        "  بعد الأخير، يظل الأول وأزرار الصفحة تعمل؛ حالة الصفحة\r\n"
        "    تتبع لغة الواجهة.\r\n"
    ),
})

_HE.update({
    "OFF": "כבוי",
    "PAUSED": "מושהה",
    "ANONYMIZED": "זהות מוסתרת",
    "TAB": "TAB",
    "Name && Location": "שם ומיקום",
    "Date && Time": "תאריך ושעה",
    "Size && Attributes": "גודל ומאפיינים",
    (
        "RECENT UPDATES (v3.0.5.255 – v3.0.5.261)\r\n"
        "---------------------------------------------------------------\r\n"
        "  The interface now has 22 languages, including Hindi, Russian, Korean,\r\n"
        "    Dutch, Turkish and Ukrainian. Hindi uses a left-to-right layout.\r\n"
        "  Equal-parts processing reads memory-mapped chunks without loading\r\n"
        "    the whole file; the split tab stays open when it finishes.\r\n"
        "  After reading a file, the next-steps guide suggests useful actions.\r\n"
        "    Reopen it in Preferences or turn it off there.\r\n"
        "  The editing context menu and session-history wording were localized.\r\n"
        "  The guide and Preferences were redesigned; the guide initializes\r\n"
        "    without flicker or interrupting file reading.\r\n"
    ): (
        "עדכונים אחרונים (v3.0.5.255 – v3.0.5.261)\r\n"
        "---------------------------------------------------------------\r\n"
        "  הממשק תומך כעת ב-22 שפות, כולל הינדית, רוסית וקוריאנית,\r\n"
        "    וגם הולנדית, טורקית ואוקראינית. פריסת ההינדית היא משמאל לימין.\r\n"
        "  חלוקה לחלקים שווים מעבדת מקטעי MMF בלי לטעון את הקובץ כולו;\r\n"
        "    לשונית החלוקה נשארת פתוחה כשהפעולה מסתיימת.\r\n"
        "  לאחר קריאת קובץ, מדריך השלבים הבאים מציע פעולות שימושיות.\r\n"
        "    אפשר לפתוח אותו מחדש או לכבות אותו בהעדפות.\r\n"
        "  תפריט ההקשר של העורך ומונחי היסטוריית ההפעלה תורגמו.\r\n"
        "  המדריך וההעדפות עוצבו מחדש; המדריך נפתח ללא הבהובים\r\n"
        "    וללא הפרעה לקריאת הקובץ.\r\n"
    ),
    "To enable it: install Go from go.dev (gofmt comes with it).":
        "כדי להפעיל: התקינו את Go מהאתר go.dev (gofmt מגיע איתו).",
    "To enable it: install a JDK (for example Eclipse Temurin) and add its bin folder to PATH or set JAVA_HOME.":
        "כדי להפעיל: התקינו JDK (למשל Eclipse Temurin) והוסיפו את תיקיית ה-bin שלו ל-PATH או הגדירו JAVA_HOME.",
    "To enable it: install the Visual Studio Build Tools (modern C#) or the .NET Framework 4.x (csc.exe, C# 5 only).":
        "כדי להפעיל: התקינו את Visual Studio Build Tools (C# מודרני) או את .NET Framework 4.x (csc.exe, C# 5 בלבד).",
    "No .partNNN files were found for this name.": "לא נמצאו קבצי .partNNN עבור שם זה.",
    "FastFile actions in the list must be accepted one at a time.":
        "יש לאשר את פעולות FastFile שברשימה אחת אחת.",
    "Recent files and folders: click to add one again (Alt+Down in the filter box). Find, remove items, properties and delete all, like the other recent lists.":
        "קבצים ותיקיות אחרונים: לחצו כדי להוסיף אחד שוב (Alt+Down בתיבת הסינון). חיפוש, הסרת פריטים, מאפיינים ומחיקת הכול, כמו ברשימות האחרונים האחרות.",
    "Next step": "השלב הבא",
    "Show the next-step guide.": "הצג את מדריך השלב הבא.",
    (
        "RECENT UPDATES (v3.0.5.262 – v3.0.5.265)\r\n"
        "---------------------------------------------------------------\r\n"
        "  Thai, Greek, Norwegian, Swedish, Danish and Icelandic bring\r\n"
        "    the interface to 28 languages. All six read left to right.\r\n"
        "  Next steps follow the current activity, such as find, filter,\r\n"
        "    split, merge or read, instead of one fixed list.\r\n"
        "  Each activity offers more follow-up actions.\r\n"
        "  A button to the left of Copy reopens the next-steps guide.\r\n"
    ): (
        "עדכונים אחרונים (v3.0.5.262 – v3.0.5.265)\r\n"
        "---------------------------------------------------------------\r\n"
        "  תאית, יוונית, נורווגית, שוודית, דנית ואיסלנדית מביאות\r\n"
        "    את הממשק ל-28 שפות. ששתן נקראות משמאל לימין.\r\n"
        "  השלבים הבאים עוקבים אחר הפעולה הנוכחית, כגון חיפוש וסינון,\r\n"
        "    פיצול, מיזוג או קריאה, במקום רשימה קבועה אחת.\r\n"
        "  כל פעולה מציעה עוד פעולות המשך.\r\n"
        "  כפתור משמאל להעתקה פותח שוב את מדריך השלבים הבאים.\r\n"
    ),
    (
        "RECENT UPDATES (v3.0.5.266 – v3.0.5.268)\r\n"
        "---------------------------------------------------------------\r\n"
        "  The next-steps guide is shorter, so the file list stays visible.\r\n"
        "  A Read icon sits inside the file path field, left of the clear X.\r\n"
        "  It uses the same glyph as Read on the toolbar and loads that path.\r\n"
    ): (
        "עדכונים אחרונים (v3.0.5.266 – v3.0.5.268)\r\n"
        "---------------------------------------------------------------\r\n"
        "  מדריך השלבים הבאים קצר יותר, כך שרשימת הקובץ נשארת גלויה.\r\n"
        "  סמל קריאה בתוך שדה הנתיב, משמאל ל-X לניקוי.\r\n"
        "  משתמש באותו ציור כמו קריאה בסרגל הכלים וטוען את הנתיב הזה.\r\n"
    ),
    (
        "RECENT UPDATES (v3.0.5.270 – v3.0.5.274)\r\n"
        "---------------------------------------------------------------\r\n"
        "  Find, Filter and Bookmarks stack as an accordion with a loading cover.\r\n"
        "  F3 / Shift+F3 no longer flash that cover when Find is already open.\r\n"
        "  While a search panel is open, overflowing list tools move into More.\r\n"
        "  Confirmation dialogs stay clickable in right-to-left mode.\r\n"
        "  After Last, First and page buttons keep working; the page status\r\n"
        "    follows the UI language.\r\n"
    ): (
        "עדכונים אחרונים (v3.0.5.270 – v3.0.5.274)\r\n"
        "---------------------------------------------------------------\r\n"
        "  חיפוש, סינון וסימניות נערמים כאקורדיון עם כיסוי טעינה.\r\n"
        "  F3 / Shift+F3 כבר לא מהבהבים את הכיסוי כשהחיפוש כבר פתוח.\r\n"
        "  כשלוח חיפוש פתוח, כלי הרשימה העודפים עוברים אל עוד.\r\n"
        "  דיאלוגי אישור נשארים לחיצים במצב ימין-לשמאל.\r\n"
        "  אחרי אחרון, ראשון וכפתורי העמוד ממשיכים לעבוד; מצב העמוד\r\n"
        "    עוקב אחר שפת הממשק.\r\n"
    ),
})

_AR.update({
    "Pause time":
        "إيقاف المهلة مؤقتًا",
    "Resume time":
        "استئناف المهلة",
    "Stops the countdown while you read the preview. The proposals wait for your decision; nothing is written until you click Accept.":
        "يوقف العد التنازلي أثناء قراءة المعاينة. تنتظر المقترحات قرارك، ولا يُكتب أي شيء حتى تنقر على \"قبول\".",
    "Resumes the countdown from where it stopped.":
        "يستأنف العد التنازلي من حيث توقف.",
    "Paused (%d s left)":
        "متوقف مؤقتًا (بقي %d ث)",
    "The countdown is paused and the proposals are kept. Accept or reject them, or resume the time. Sending another request discards them.":
        "العد التنازلي متوقف مؤقتًا والمقترحات محفوظة. اقبلها أو ارفضها أو استأنف المهلة. إرسال طلب آخر يتجاهلها.",
    "Attention: %s changed after these edits were proposed, so the line numbers may point to other text. Check the preview before applying.":
        "تنبيه: تغيّر %s بعد اقتراح هذه التعديلات، وقد تشير أرقام الأسطر إلى نص آخر. تحقق من المعاينة قبل التطبيق.",
    "Pause time stops the countdown while you read the proposed edits. Nothing is written until you click Accept.|Replace ; with , in lines 2 to 6 of clientes.csv.":
        "يوقف زر إيقاف المهلة مؤقتًا العد التنازلي أثناء قراءة التعديلات المقترحة. لا يُكتب أي شيء حتى تنقر على \"قبول\".|استبدل ; بـ , في الأسطر من 2 إلى 6 من clientes.csv.",
})

_HE.update({
    "Pause time":
        "השהיית הזמן",
    "Resume time":
        "חידוש הזמן",
    "Stops the countdown while you read the preview. The proposals wait for your decision; nothing is written until you click Accept.":
        "עוצר את הספירה לאחור בזמן קריאת התצוגה המקדימה. ההצעות ממתינות להחלטתכם; לא נכתב כלום עד שתלחצו על אישור.",
    "Resumes the countdown from where it stopped.":
        "ממשיך את הספירה לאחור מהמקום שבו נעצרה.",
    "Paused (%d s left)":
        "מושהה (נותרו %d שנ')",
    "The countdown is paused and the proposals are kept. Accept or reject them, or resume the time. Sending another request discards them.":
        "הספירה לאחור מושהית וההצעות נשמרות. אשרו או דחו אותן, או חדשו את הזמן. שליחת בקשה אחרת מבטלת אותן.",
    "Attention: %s changed after these edits were proposed, so the line numbers may point to other text. Check the preview before applying.":
        "שימו לב: %s השתנה לאחר שהעריכות האלה הוצעו, ולכן מספרי השורות עשויים להצביע על טקסט אחר. בדקו את התצוגה המקדימה לפני ההחלה.",
    "Pause time stops the countdown while you read the proposed edits. Nothing is written until you click Accept.|Replace ; with , in lines 2 to 6 of clientes.csv.":
        "השהיית הזמן עוצרת את הספירה לאחור בזמן קריאת העריכות המוצעות. לא נכתב כלום עד שתלחצו על אישור.|החלף ; ב-, בשורות 2 עד 6 של clientes.csv.",
    "Use partial count":
        "שימוש בספירה חלקית",
    "Stops the current count and continues the diagnosis with what was already read. The report says how far it went.":
        "עוצר את הספירה הנוכחית וממשיך את האבחון עם מה שכבר נקרא. הדוח מציין עד לאן היא הגיעה.",
    "%s: a line longer than %d bytes was cut. The rest of that line was not read.":
        "%s: שורה ארוכה מ-%d בתים נחתכה. שאר השורה לא נקרא.",
    "The first line is data, not a header: the columns are c1, c2, c3... by position.":
        "השורה הראשונה היא נתונים ולא כותרת: העמודות הן c1, c2, c3... לפי המיקום.",
    "Web server access log recognized. Columns: %s.":
        "זוהה יומן גישה של שרת אינטרנט. עמודות: %s.",
    "%d line(s) do not follow the log format; their columns are empty.":
        "מספר השורות שאינן תואמות לתבנית היומן: %d; העמודות שלהן ריקות.",
    "A line longer than %d bytes was cut. The SQL result may miss data on that line.":
        "שורה ארוכה מ-%d בתים נחתכה. ייתכן שתוצאת ה-SQL תחסיר נתונים מאותה שורה.",
    "A line longer than %d bytes was cut. The counts skip the unread rest of that line.":
        "שורה ארוכה מ-%d בתים נחתכה. הספירה מדלגת על יתרת השורה שלא נקראה.",
})

_AR.update({
    "Recipes...":
        "الوصفات...",
    "Save as recipe...":
        "حفظ كوصفة...",
    "Keeps the macro of the panel under a name, to use it on other files":
        "يحفظ ماكرو اللوحة باسم لاستخدامه مع ملفات أخرى",
    "Python macro recipes":
        "وصفات ماكرو Python",
    "Open in the panel":
        "فتح في اللوحة",
    "Rename recipe...":
        "إعادة تسمية الوصفة...",
    "Delete recipe":
        "حذف الوصفة",
    "No recipe saved yet. Accept or write a macro and click \"%s\" in the macro panel.":
        "لا توجد وصفات محفوظة بعد. اقبل ماكرو أو اكتبه ثم انقر على \"%s\" في لوحة الماكرو.",
    "Opening a recipe only puts its code in the panel. Recipes are plain text files in %s":
        "فتح الوصفة يضع الكود في اللوحة فقط. الوصفات ملفات نصية عادية في %s",
    "Recipe name:":
        "اسم الوصفة:",
    "Delete the recipe \"%s\"? This cannot be undone.":
        "حذف الوصفة \"%s\"؟ لا يمكن التراجع عن ذلك.",
    "A recipe named \"%s\" already exists. Replace its code?":
        "توجد بالفعل وصفة باسم \"%s\". هل تريد استبدال الكود الخاص بها؟",
    "The name \"%s\" is already used by another recipe. Choose another name.":
        "الاسم \"%s\" مستخدم بالفعل في وصفة أخرى. اختر اسمًا آخر.",
    "Invalid name. Use from 1 to %d characters, on a single line.":
        "اسم غير صالح. استخدم من 1 إلى %d حرفًا في سطر واحد.",
    "There is no macro to save in the panel. It needs def transform(line, ctx) and up to %d characters.":
        "لا يوجد ماكرو لحفظه في اللوحة. يجب أن يحتوي على def transform(line, ctx) وألا يتجاوز %d حرفًا.",
    "This recipe is damaged or was edited outside FastFile. It cannot be opened, only deleted.":
        "هذه الوصفة تالفة أو جرى تعديلها خارج FastFile. لا يمكن فتحها، بل حذفها فقط.",
    "This recipe was saved by a newer version of FastFile. It cannot be opened or renamed here.":
        "حُفظت هذه الوصفة بإصدار أحدث من FastFile. لا يمكن فتحها أو إعادة تسميتها هنا.",
    "The recipe could not be read. The file may have been deleted, be in use or not allow access.":
        "تعذرت قراءة الوصفة. ربما حُذف الملف أو أنه قيد الاستخدام أو لا يسمح بالوصول.",
    "No access to the recipe folder. Nothing was changed. Folder: %s Windows message: %s":
        "لا يمكن الوصول إلى مجلد الوصفات. لم يتغير شيء. المجلد: %s رسالة Windows: %s",
    "The name or the code seems to contain personal data (e-mail, document, card or phone number).":
        "يبدو أن الاسم أو الكود يحتوي على بيانات شخصية (بريد إلكتروني أو رقم وثيقة أو بطاقة أو هاتف).",
    "The name or the code contains a file path or the name of the open file.":
        "يحتوي الاسم أو الكود على مسار ملف أو اسم الملف المفتوح.",
    "The recipe is stored as plain text. Save it anyway?":
        "تُحفظ الوصفة كنص عادي. هل تريد حفظها رغم ذلك؟",
    "Recipe saved: %s":
        "حُفظت الوصفة: %s",
    "Recipe in the panel: %s. Nothing was run.":
        "الوصفة في اللوحة: %s. لم يُشغَّل أي شيء.",
    "Recipe in the panel: %s. Open a file and click \"%s\" to see the preview.":
        "الوصفة في اللوحة: %s. افتح ملفًا وانقر على \"%s\" لرؤية المعاينة.",
})

_HE.update({
    "Recipes...":
        "מתכונים...",
    "Save as recipe...":
        "שמירה כמתכון...",
    "Keeps the macro of the panel under a name, to use it on other files":
        "שומר את המאקרו שבחלונית בשם, לשימוש בקבצים אחרים",
    "Python macro recipes":
        "מתכוני מאקרו Python",
    "Open in the panel":
        "פתיחה בחלונית",
    "Rename recipe...":
        "שינוי שם המתכון...",
    "Delete recipe":
        "מחיקת המתכון",
    "No recipe saved yet. Accept or write a macro and click \"%s\" in the macro panel.":
        "עדיין לא נשמרו מתכונים. אשרו או כתבו מאקרו ולחצו על \"%s\" בחלונית המאקרו.",
    "Opening a recipe only puts its code in the panel. Recipes are plain text files in %s":
        "פתיחת מתכון רק מציבה את הקוד בחלונית. המתכונים הם קובצי טקסט פשוט בתיקייה %s",
    "Recipe name:":
        "שם המתכון:",
    "Delete the recipe \"%s\"? This cannot be undone.":
        "למחוק את המתכון \"%s\"? לא ניתן לבטל פעולה זו.",
    "A recipe named \"%s\" already exists. Replace its code?":
        "כבר קיים מתכון בשם \"%s\". להחליף את הקוד שלו?",
    "The name \"%s\" is already used by another recipe. Choose another name.":
        "השם \"%s\" כבר בשימוש במתכון אחר. בחרו שם אחר.",
    "Invalid name. Use from 1 to %d characters, on a single line.":
        "שם לא תקין. השתמשו ב-1 עד %d תווים, בשורה אחת.",
    "There is no macro to save in the panel. It needs def transform(line, ctx) and up to %d characters.":
        "אין בחלונית מאקרו לשמירה. נדרש def transform(line, ctx) ועד %d תווים.",
    "This recipe is damaged or was edited outside FastFile. It cannot be opened, only deleted.":
        "המתכון הזה פגום או נערך מחוץ ל-FastFile. לא ניתן לפתוח אותו, רק למחוק.",
    "This recipe was saved by a newer version of FastFile. It cannot be opened or renamed here.":
        "המתכון הזה נשמר בגרסה חדשה יותר של FastFile. לא ניתן לפתוח אותו או לשנות את שמו כאן.",
    "The recipe could not be read. The file may have been deleted, be in use or not allow access.":
        "לא ניתן לקרוא את המתכון. ייתכן שהקובץ נמחק, נמצא בשימוש או אינו מאפשר גישה.",
    "No access to the recipe folder. Nothing was changed. Folder: %s Windows message: %s":
        "אין גישה לתיקיית המתכונים. דבר לא השתנה. תיקייה: %s הודעת Windows: %s",
    "The name or the code seems to contain personal data (e-mail, document, card or phone number).":
        "נראה שהשם או הקוד מכילים מידע אישי (דוא\"ל, מספר מסמך, כרטיס או טלפון).",
    "The name or the code contains a file path or the name of the open file.":
        "השם או הקוד מכילים נתיב קובץ או את שם הקובץ הפתוח.",
    "The recipe is stored as plain text. Save it anyway?":
        "המתכון נשמר כטקסט פשוט. לשמור בכל זאת?",
    "Recipe saved: %s":
        "המתכון נשמר: %s",
    "Recipe in the panel: %s. Nothing was run.":
        "המתכון בחלונית: %s. דבר לא הופעל.",
    "Recipe in the panel: %s. Open a file and click \"%s\" to see the preview.":
        "המתכון בחלונית: %s. פתחו קובץ ולחצו על \"%s\" כדי לראות תצוגה מקדימה.",
})

_AR.update({
    "Search by name or description":
        "البحث بالاسم أو الوصف",
    "More":
        "المزيد",
    "Edit description...":
        "تحرير الوصف...",
    "Description (optional):":
        "الوصف (اختياري):",
    "Duplicate":
        "تكرار",
    "Export recipe...":
        "تصدير الوصفة...",
    "Export all to a folder...":
        "تصدير الكل إلى مجلد...",
    "Import recipes...":
        "استيراد وصفات...",
    "Recipes exported: %d. Location: %s":
        "الوصفات المصدَّرة: %d. الموقع: %s",
    "Imported: %d. Already saved: %d. Refused (damaged or from a later version): %d.\r\nRead the code before running it: a macro runs with your Windows permissions.":
        "المستوردة: %d. المحفوظة مسبقًا: %d. المرفوضة (تالفة أو من إصدار أحدث): %d.\r\nاقرأ الكود قبل تشغيله: يعمل الماكرو بأذوناتك في Windows.",
    "No recipe matches the search.":
        "لا توجد وصفة تطابق البحث.",
    "FastFile recipes":
        "وصفات FastFile",
    "Parameters...":
        "المعلمات...",
    "Macro parameters":
        "معلمات الماكرو",
    "The values go into the code in the panel. Nothing runs now.":
        "تُوضع القيم في الكود داخل اللوحة. لن يعمل أي شيء الآن.",
    "This macro has no parameters. To create one, put a constant at the start of a line, outside transform, and mark it like this:":
        "لا توجد معلمات في هذا الماكرو. لإنشاء معلمة، ضع ثابتًا في بداية سطر خارج transform وميّزه هكذا:",
    "Column number":
        "رقم العمود",
    "This parameter needs a valid number: %s":
        "تحتاج هذه المعلمة إلى رقم صالح: %s",
    "The file changed on disk after it was read. The macro may run on the wrong lines or leave lines out.\r\nYes = read the file again and do not run now.\r\nNo = run anyway.\r\nCancel = do not run.":
        "تغيّر الملف على القرص بعد قراءته. قد يعمل الماكرو على أسطر خاطئة أو يتجاهل بعض الأسطر.\r\nنعم = قراءة الملف من جديد وعدم التشغيل الآن.\r\nلا = التشغيل على أي حال.\r\nإلغاء = عدم التشغيل.",
    "Choose another name: the result cannot replace the open file.":
        "اختر اسمًا آخر: لا يمكن أن تحل النتيجة محل الملف المفتوح.",
    "The incomplete result file was removed.":
        "تمت إزالة ملف النتيجة غير المكتمل.",
    "The result is complete, but the chosen name could not be used. It was kept in: %s":
        "النتيجة مكتملة، لكن تعذّر استخدام الاسم المختار. وهي محفوظة في: %s",
    "The Python engine stopped before finishing. The result is not complete.":
        "توقف محرك Python قبل الانتهاء. النتيجة غير مكتملة.",
    "Lines with characters that the file encoding cannot store (saved as \"?\"): %s":
        "أسطر بها أحرف لا يدعمها ترميز الملف (حُفظت كـ \"?\"): %s",
    "The sample takes lines from the beginning, middle and end. A macro that adds up values from line to line may show different numbers in the middle and at the end.":
        "تأخذ العينة أسطرًا من البداية والوسط والنهاية. قد يعرض الماكرو الذي يجمع القيم من سطر إلى آخر أرقامًا مختلفة في الوسط والنهاية.",
    "The full result will be written to a new file. You choose the name and the folder in the next step.":
        "ستُكتب النتيجة الكاملة في ملف جديد. تختار الاسم والمجلد في الخطوة التالية.",
    "Show the preview of the recipe \"%s\" on %s? The macro code will run on a sample of up to 200 lines only. The file is not changed, and running on every line asks for another confirmation.":
        "هل تريد عرض معاينة الوصفة \"%s\" على %s؟ سيعمل كود الماكرو على عينة لا تتجاوز 200 سطر فقط. لن يتغير الملف، ويتطلب التشغيل على كل الأسطر تأكيدًا آخر.",
})

_HE.update({
    "Search by name or description":
        "חיפוש לפי שם או תיאור",
    "More":
        "עוד",
    "Edit description...":
        "עריכת התיאור...",
    "Description (optional):":
        "תיאור (אופציונלי):",
    "Duplicate":
        "שכפול",
    "Export recipe...":
        "ייצוא המתכון...",
    "Export all to a folder...":
        "ייצוא הכול לתיקייה...",
    "Import recipes...":
        "ייבוא מתכונים...",
    "Recipes exported: %d. Location: %s":
        "מתכונים שיוצאו: %d. מיקום: %s",
    "Imported: %d. Already saved: %d. Refused (damaged or from a later version): %d.\r\nRead the code before running it: a macro runs with your Windows permissions.":
        "יובאו: %d. כבר שמורים: %d. נדחו (פגומים או מגרסה חדשה יותר): %d.\r\nיש לקרוא את הקוד לפני ההרצה: מאקרו רץ עם ההרשאות שלך ב-Windows.",
    "No recipe matches the search.":
        "אין מתכון שתואם לחיפוש.",
    "FastFile recipes":
        "מתכונים של FastFile",
    "Parameters...":
        "פרמטרים...",
    "Macro parameters":
        "פרמטרים של המאקרו",
    "The values go into the code in the panel. Nothing runs now.":
        "הערכים נכנסים לקוד שבחלונית. שום דבר לא רץ כעת.",
    "This macro has no parameters. To create one, put a constant at the start of a line, outside transform, and mark it like this:":
        "למאקרו הזה אין פרמטרים. כדי ליצור פרמטר, יש להציב קבוע בתחילת שורה, מחוץ ל-transform, ולסמן אותו כך:",
    "Column number":
        "מספר העמודה",
    "This parameter needs a valid number: %s":
        "לפרמטר הזה דרוש מספר תקין: %s",
    "The file changed on disk after it was read. The macro may run on the wrong lines or leave lines out.\r\nYes = read the file again and do not run now.\r\nNo = run anyway.\r\nCancel = do not run.":
        "הקובץ השתנה בדיסק לאחר שנקרא. המאקרו עלול לרוץ על שורות שגויות או לדלג על שורות.\r\nכן = לקרוא את הקובץ שוב ולא להריץ כעת.\r\nלא = להריץ בכל זאת.\r\nביטול = לא להריץ.",
    "Choose another name: the result cannot replace the open file.":
        "יש לבחור שם אחר: התוצאה אינה יכולה להחליף את הקובץ הפתוח.",
    "The incomplete result file was removed.":
        "קובץ התוצאה החלקי הוסר.",
    "The result is complete, but the chosen name could not be used. It was kept in: %s":
        "התוצאה הושלמה, אך לא ניתן היה להשתמש בשם שנבחר. היא נשמרה ב: %s",
    "The Python engine stopped before finishing. The result is not complete.":
        "מנוע Python נעצר לפני הסיום. התוצאה אינה מלאה.",
    "Lines with characters that the file encoding cannot store (saved as \"?\"): %s":
        "שורות עם תווים שקידוד הקובץ אינו תומך בהם (נשמרו כ-\"?\"): %s",
    "The sample takes lines from the beginning, middle and end. A macro that adds up values from line to line may show different numbers in the middle and at the end.":
        "הדגימה לוקחת שורות מההתחלה, מהאמצע ומהסוף. מאקרו שצובר ערכים משורה לשורה עשוי להציג מספרים אחרים באמצע ובסוף.",
    "The full result will be written to a new file. You choose the name and the folder in the next step.":
        "התוצאה המלאה תיכתב לקובץ חדש. את השם והתיקייה בוחרים בשלב הבא.",
    "Show the preview of the recipe \"%s\" on %s? The macro code will run on a sample of up to 200 lines only. The file is not changed, and running on every line asks for another confirmation.":
        "להציג תצוגה מקדימה של המתכון \"%s\" על %s? קוד המאקרו ירוץ רק על דגימה של עד 200 שורות. הקובץ אינו משתנה, והרצה על כל השורות דורשת אישור נוסף.",
})

_AR.update({
    "RECENT UPDATES (v3.0.5.281 – v3.0.5.290)":
        "التحديثات الأخيرة (v3.0.5.281 – v3.0.5.290)",
    "Giant files: an edit that makes the file longer can be undone after a failure;":
        "الملفات العملاقة: يمكن التراجع عن تعديل يزيد حجم الملف بعد حدوث عطل؛",
    "exports, merges and the AI agent no longer trust an outdated line index.":
        "ولم تعد عمليات التصدير والدمج ووكيل الذكاء الاصطناعي تعتمد على فهرس أسطر قديم.",
    "Instant Open counts the exact lines in the background and shows the percentage.":
        "يحسب الفتح الفوري عدد الأسطر الدقيق في الخلفية ويعرض النسبة المئوية.",
    "AI Developer (Ctrl+Alt+B) generates source code and checks its syntax without running it.":
        "مطور الذكاء الاصطناعي (Ctrl+Alt+B) ينشئ الشيفرة المصدرية ويتحقق من صياغتها دون تشغيلها.",
    "AI agent and AI diagnosis keep a run history. Clicking a finding opens the file at its line.":
        "يحتفظ وكيل الذكاء الاصطناعي وتشخيص الذكاء الاصطناعي بسجل التشغيل. النقر على نتيجة يفتح الملف عند سطرها.",
    "AI diagnosis counts ERROR/WARN lines and personal data, compares two folders and can be resumed.":
        "يحصي تشخيص الذكاء الاصطناعي أسطر ERROR/WARN والبيانات الشخصية، ويقارن مجلدين، ويمكن استئنافه.",
    "SQL joins two CSV files and reads web access logs. Long numbers are compared exactly.":
        "يربط SQL ملفي CSV ويقرأ سجلات الوصول إلى الويب. تُقارن الأرقام الطويلة بدقة تامة.",
    "Pause time stops the countdown while you read the proposed edits.":
        "إيقاف المهلة مؤقتًا يوقف العد التنازلي أثناء قراءة التعديلات المقترحة.",
    "Python macros can be saved as recipes with parameters. The full result goes to a new file.":
        "يمكن حفظ وحدات ماكرو Python كوصفات ذات معلمات. تُكتب النتيجة الكاملة في ملف جديد.",
    "Compare: F7 and F8 go to the previous and the next difference;":
        "المقارنة: ينتقل F7 وF8 إلى الاختلاف السابق والتالي؛",
    "the session history can restore the previous state of a line.":
        "ويمكن لسجل الجلسة استعادة الحالة السابقة لسطر.",
    "Preferences: your own AI server, regional formats and log severity colors.":
        "التفضيلات: خادم ذكاء اصطناعي خاص بك، والتنسيقات الإقليمية، وألوان خطورة السجل.",
    "Ctrl+Alt+A toggles the FastFile AI Assistant (v3.0.5.291). Natural-language ops + compose: generate Word/RTF/DOCX/ODT/PDF summaries and source (.py/.js/.ts/.go/.java/...). Files go to fastfile_assistant\\ (not fastfile_temp). Clear/Copy reply buttons. Safety lock blocks malware, disk format, OS shell, and dangerous extensions. count_matching_lines counts contains/partial matches locally (AI-first). Ask to open the Nth Recent Files entry. Local tools when possible (filter+export, replace, split). Ctrl+L opens the docked FilterBar (MRU 20). Status bar Mode/Wrap/Tail/Filter click toggles. SQL and file-content questions stay in the Assistant (Ctrl+Alt+A); Python engines run in the background. With focus in the panel: Ctrl+H/L/F, Ctrl+Shift+L/Q, Ctrl+Z/Y, Ctrl+C/V. UI languages: 30 (incl. Japanese, Chinese Simplified/Traditional). Optional startup (ASkin.ini: AssistantShowOnStartup). AssistantLog=1 appends Assistant.log.":
        "Ctrl+Alt+A يُظهر مساعد FastFile للذكاء الاصطناعي أو يخفيه (v3.0.5.291). عمليات باللغة الطبيعية وإنشاء: ملخصات Word/RTF/DOCX/ODT/PDF وشيفرة مصدرية (.py/.js/.ts/.go/.java/...). تُحفظ الملفات في fastfile_assistant\\ (وليس fastfile_temp). زرّا مسح الرد ونسخه. يمنع قفل الأمان البرمجيات الخبيثة وتهيئة القرص وأوامر النظام والامتدادات الخطرة. يحصي count_matching_lines التطابقات الجزئية محليًا (AI-first). يمكنك طلب فتح الملف رقم N من الملفات الأخيرة. تُستخدم الأدوات المحلية عند الإمكان (تصفية+تصدير، استبدال، تقسيم). Ctrl+L يفتح FilterBar المثبت (MRU 20). انقر Mode/Wrap/Tail/Filter في شريط الحالة للتبديل. تبقى أسئلة SQL ومحتوى الملف في المساعد (Ctrl+Alt+A)، وتعمل محركات Python في الخلفية. عند التركيز على اللوحة: Ctrl+H/L/F، Ctrl+Shift+L/Q، Ctrl+Z/Y، Ctrl+C/V. لغات الواجهة: 30 (منها اليابانية والصينية المبسطة/التقليدية). الظهور عند بدء التشغيل اختياري (ASkin.ini: AssistantShowOnStartup). AssistantLog=1 يضيف إلى Assistant.log.",
    "Representative sample: %d of %d source-file lines":
        "عينة ممثلة: %d من %d من أسطر الملف المصدر",
    "Representative sample: %d of %d selected rows":
        "عينة ممثلة: %d من %d من الأسطر المحددة",
    "Cancel the running search / filter (Esc)":
        "إلغاء البحث / التصفية الجارية (Esc)",
    "Copying filtered lines...":
        "جارٍ نسخ الأسطر المصفاة...",
    "Filtering file...":
        "جارٍ تصفية الملف...",
    "Searching in file...":
        "جارٍ البحث في الملف...",
    "Finding all occurrences...":
        "جارٍ البحث عن كل التطابقات...",
    "UTF-16 LE files display and save with correct line breaks;":
        "تُعرض ملفات UTF-16 LE وتُحفظ بفواصل أسطر صحيحة؛",
    "the trailing blank line stays editable and paste is not doubled.":
        "يبقى السطر الفارغ الأخير قابلاً للتحرير ولا يتكرر اللصق.",
    "Main ribbon toggles use a soft ON face with a check mark;":
        "تستخدم أزرار التبديل في الشريط الرئيسي مظهر تشغيل هادئًا مع علامة صح؛",
    "click again closes that tab; tiles stay square.":
        "النقر مرة أخرى يغلق علامة التبويب؛ وتبقى المربعات بشكلها.",
    "Recent Files shows a Saved session column and opens from the toolbar.":
        "تعرض الملفات الأخيرة عمود الجلسة المحفوظة وتُفتح من شريط الأدوات.",
    "Close all is on the tab menu; soft selection and soft bookmarks keep readable text.":
        "إغلاق الكل موجود في قائمة علامات التبويب؛ ويبقى النص مقروءًا مع التحديد والإشارات بألوان هادئة.",
    "Ctrl+wheel zooms only the active tab; Shift+click selects a range":
        "Ctrl+عجلة الفأرة يكبّر علامة التبويب النشطة فقط؛ وShift+نقر يحدد نطاقًا",
    "in the list and the checklist.":
        "في القائمة وفي قائمة الاختيار.",
    "Right to left: Arabic and Hebrew mirror forms, dialogs and controls":
        "من اليمين إلى اليسار: تعكس العربية والعبرية النماذج ومربعات الحوار وعناصر التحكم",
    "built in code. File text stays left to right.":
        "المنشأة في الشيفرة. ويبقى نص الملف من اليسار إلى اليمين.",
    "The interface has 16 languages. Arabic and Hebrew are fully translated.":
        "تتوفر الواجهة بـ 16 لغة. العربية والعبرية مترجمتان بالكامل.",
    "The language list shows a flag beside each name.":
        "تعرض قائمة اللغات علمًا بجانب كل اسم.",
    "In Arabic and Hebrew the file-list columns read from the right.":
        "في العربية والعبرية تُقرأ أعمدة قائمة الملف من اليمين.",
    "The line number sits on the right. Text in each cell stays left to right.":
        "يظهر رقم السطر على اليمين. ويبقى النص في كل خلية من اليسار إلى اليمين.",
    "The language menu widens so a name is not cut off.":
        "تتسع قائمة اللغات حتى لا يُقتطع أي اسم.",
    "Equal parts is on the toolbar, right after Merge files (Ctrl+Shift+P).":
        "الأجزاء المتساوية موجودة في شريط الأدوات بعد دمج الملفات مباشرة (Ctrl+Shift+P).",
    "It opens Split file into equal parts.":
        "ويفتح تقسيم الملف إلى أجزاء متساوية.",
    "Hide the hit list (keeps the Find panel open)":
        "إخفاء قائمة النتائج (تبقى لوحة البحث مفتوحة)",
    "Show the hit list":
        "إظهار قائمة النتائج",
    "In this mode, define N in \"Equal parts count\" and the app keeps full lines.":
        "في هذا الوضع، حدد N في \"عدد الأجزاء المتساوية\" وسيحافظ التطبيق على الأسطر كاملة.",
    "Instant Open (Zero Scan) in %s. Total lines: %d.":
        "الفتح الفوري (Zero Scan) خلال %s. إجمالي الأسطر: %d.",
    "Python macro sample lines":
        "أسطر عينة ماكرو Python",
    "Samples are spread across selected rows, or across the whole file when nothing is selected.":
        "تُوزّع العينات على الأسطر المحددة، أو على الملف كله إذا لم يُحدد شيء.",
    "No session saved for this file yet. After you open it, use Session → Save session now (Ctrl+Alt+S).":
        "لا توجد جلسة محفوظة لهذا الملف بعد. بعد فتحه، استخدم الجلسة ← حفظ الجلسة الآن (Ctrl+Alt+S).",
    "\"%s\" has a saved session. Open the file to restore cursor, bookmarks and filters.":
        "للملف \"%s\" جلسة محفوظة. افتح الملف لاستعادة المؤشر والإشارات المرجعية وعوامل التصفية.",
    "Remaining: ~%s":
        "المتبقي: ~%s",
    "Files: %d / %d":
        "الملفات: %d / %d",
    "Matches: %d":
        "التطابقات: %d",
    "%d file(s) found":
        "عدد الملفات التي عُثر عليها: %d",
    "Listing files in the selected sources...":
        "جارٍ سرد الملفات في المصادر المحددة...",
    "Searching files (glob / grep)...":
        "جارٍ البحث في الملفات (glob / grep)...",
    "Added %d lines to the selection; %d selected in total.":
        "أُضيف %d من الأسطر إلى التحديد؛ الإجمالي المحدد: %d.",
    "Invalid range. Enter one or more ranges between 1 and %d, for example 5-20; 200-400.":
        "نطاق غير صالح. أدخل نطاقًا واحدًا أو أكثر بين 1 و%d، مثل 5-20; 200-400.",
    "Line numbers are omitted because the selection exceeds %d lines.":
        "حُذفت أرقام الأسطر لأن التحديد يتجاوز %d من الأسطر.",
    "Select lines by range...":
        "تحديد الأسطر حسب النطاق...",
    "Enter one or more 1-based line ranges from 1 to %d (for example 5-20; 200-400). Separate ranges with ; or ,. Existing selections are preserved.":
        "أدخل نطاق أسطر واحدًا أو أكثر من 1 إلى %d (مثل 5-20; 200-400). افصل بين النطاقات بـ ; أو ,. يُحتفظ بالتحديدات الحالية.",
    "Select lines by range":
        "تحديد الأسطر حسب النطاق",
    "Rust, Ruby, Kotlin, Swift":
        "Rust، Ruby، Kotlin، Swift",
    "Generated the same way (.rs, .rb, .kt, .swift), but not validated yet.":
        "تُنشأ بالطريقة نفسها (.rs, .rb, .kt, .swift)، لكن لا يُتحقق منها بعد.",
    "write a Rust function that reverses a string":
        "اكتب دالة Rust تعكس سلسلة نصية",
    "Rust, Ruby, Kotlin, Swift and Delphi / Pascal are generated but not validated yet.":
        "تُنشأ شيفرات Rust وRuby وKotlin وSwift وDelphi / Pascal لكن لا يُتحقق منها بعد.",
    "Close all %d open tabs?":
        "هل تريد إغلاق كل علامات التبويب المفتوحة (%d)؟",
    "%d tab(s) from the last session were restored.":
        "عدد علامات التبويب المستعادة من الجلسة السابقة: %d.",
    "RECENT UPDATES (v3.0.5.275 – v3.0.5.280)":
        "التحديثات الأخيرة (v3.0.5.275 – v3.0.5.280)",
    "RECENT FEATURES (v3.0.5.250 – v3.0.5.254)":
        "RECENT FEATURES (v3.0.5.250 – v3.0.5.254)",
})

_HE.update({
    "RECENT UPDATES (v3.0.5.281 – v3.0.5.290)":
        "עדכונים אחרונים (v3.0.5.281 – v3.0.5.290)",
    "Giant files: an edit that makes the file longer can be undone after a failure;":
        "קבצי ענק: אפשר לבטל לאחר תקלה עריכה שמאריכה את הקובץ;",
    "exports, merges and the AI agent no longer trust an outdated line index.":
        "ייצוא, מיזוג וסוכן הבינה המלאכותית אינם מסתמכים עוד על אינדקס שורות לא מעודכן.",
    "Instant Open counts the exact lines in the background and shows the percentage.":
        "הפתיחה המיידית סופרת את מספר השורות המדויק ברקע ומציגה את האחוז.",
    "AI Developer (Ctrl+Alt+B) generates source code and checks its syntax without running it.":
        "מפתח AI (Ctrl+Alt+B) יוצר קוד מקור ובודק את התחביר בלי להריץ אותו.",
    "AI agent and AI diagnosis keep a run history. Clicking a finding opens the file at its line.":
        "סוכן הבינה המלאכותית ואבחון AI שומרים היסטוריית הרצות. לחיצה על ממצא פותחת את הקובץ בשורה שלו.",
    "AI diagnosis counts ERROR/WARN lines and personal data, compares two folders and can be resumed.":
        "אבחון AI סופר שורות ERROR/WARN ונתונים אישיים, משווה שתי תיקיות וניתן להמשיך אותו.",
    "SQL joins two CSV files and reads web access logs. Long numbers are compared exactly.":
        "SQL מצליב שני קובצי CSV וקורא יומני גישה לאינטרנט. מספרים ארוכים מושווים במדויק.",
    "Pause time stops the countdown while you read the proposed edits.":
        "השהיית הזמן עוצרת את הספירה לאחור בזמן קריאת העריכות המוצעות.",
    "Python macros can be saved as recipes with parameters. The full result goes to a new file.":
        "אפשר לשמור פקודות מאקרו של Python כמתכונים עם פרמטרים. התוצאה המלאה נכתבת לקובץ חדש.",
    "Compare: F7 and F8 go to the previous and the next difference;":
        "השוואה: F7 ו-F8 עוברים להבדל הקודם ולהבדל הבא;",
    "the session history can restore the previous state of a line.":
        "היסטוריית ההפעלה יכולה לשחזר את המצב הקודם של שורה.",
    "Preferences: your own AI server, regional formats and log severity colors.":
        "העדפות: שרת AI משלך, תבניות אזוריות וצבעים לחומרת היומן.",
    "Ctrl+Alt+A toggles the FastFile AI Assistant (v3.0.5.291). Natural-language ops + compose: generate Word/RTF/DOCX/ODT/PDF summaries and source (.py/.js/.ts/.go/.java/...). Files go to fastfile_assistant\\ (not fastfile_temp). Clear/Copy reply buttons. Safety lock blocks malware, disk format, OS shell, and dangerous extensions. count_matching_lines counts contains/partial matches locally (AI-first). Ask to open the Nth Recent Files entry. Local tools when possible (filter+export, replace, split). Ctrl+L opens the docked FilterBar (MRU 20). Status bar Mode/Wrap/Tail/Filter click toggles. SQL and file-content questions stay in the Assistant (Ctrl+Alt+A); Python engines run in the background. With focus in the panel: Ctrl+H/L/F, Ctrl+Shift+L/Q, Ctrl+Z/Y, Ctrl+C/V. UI languages: 30 (incl. Japanese, Chinese Simplified/Traditional). Optional startup (ASkin.ini: AssistantShowOnStartup). AssistantLog=1 appends Assistant.log.":
        "Ctrl+Alt+A מציג או מסתיר את עוזר ה-AI של FastFile (v3.0.5.291). פעולות בשפה טבעית ויצירה: סיכומי Word/RTF/DOCX/ODT/PDF וקוד מקור (.py/.js/.ts/.go/.java/...). הקבצים נשמרים ב-fastfile_assistant\\ (לא ב-fastfile_temp). לחצני ניקוי והעתקה של התשובה. נעילת הבטיחות חוסמת תוכנות זדוניות, אתחול דיסק, מעטפת מערכת הפעלה וסיומות מסוכנות. count_matching_lines סופר התאמות חלקיות באופן מקומי (AI-first). אפשר לבקש לפתוח את הקובץ ה-N ברשימת הקבצים האחרונים. כלים מקומיים כשאפשר (סינון+ייצוא, החלפה, פיצול). Ctrl+L פותח את FilterBar המעוגן (MRU 20). לחיצה על Mode/Wrap/Tail/Filter בשורת המצב מחליפה מצב. שאלות SQL ושאלות על תוכן הקובץ נשארות בעוזר (Ctrl+Alt+A); מנועי Python פועלים ברקע. כשהמיקוד בלוח: Ctrl+H/L/F, Ctrl+Shift+L/Q, Ctrl+Z/Y, Ctrl+C/V. שפות ממשק: 30 (כולל יפנית וסינית מפושטת/מסורתית). הצגה בהפעלה היא אופציונלית (ASkin.ini: AssistantShowOnStartup). AssistantLog=1 מוסיף ל-Assistant.log.",
    "Representative sample: %d of %d source-file lines":
        "דגימה מייצגת: %d מתוך %d שורות של קובץ המקור",
    "Representative sample: %d of %d selected rows":
        "דגימה מייצגת: %d מתוך %d שורות שנבחרו",
    "Cancel the running search / filter (Esc)":
        "ביטול החיפוש / הסינון הפעיל (Esc)",
    "Copying filtered lines...":
        "מעתיק שורות מסוננות...",
    "Filtering file...":
        "מסנן את הקובץ...",
    "Searching in file...":
        "מחפש בקובץ...",
    "Finding all occurrences...":
        "מחפש את כל המופעים...",
    "UTF-16 LE files display and save with correct line breaks;":
        "קובצי UTF-16 LE מוצגים ונשמרים עם מעברי שורה נכונים;",
    "the trailing blank line stays editable and paste is not doubled.":
        "השורה הריקה האחרונה נשארת ניתנת לעריכה וההדבקה אינה מוכפלת.",
    "Main ribbon toggles use a soft ON face with a check mark;":
        "לחצני המתג ברצועה הראשית מוצגים במצב פעיל עדין עם סימן וי;",
    "click again closes that tab; tiles stay square.":
        "לחיצה נוספת סוגרת את הלשונית; האריחים נשארים מרובעים.",
    "Recent Files shows a Saved session column and opens from the toolbar.":
        "הקבצים האחרונים מציגים עמודת הפעלה שמורה ונפתחים מסרגל הכלים.",
    "Close all is on the tab menu; soft selection and soft bookmarks keep readable text.":
        "סגירת הכול נמצאת בתפריט הלשוניות; הבחירה והסימניות בצבע עדין שומרות על טקסט קריא.",
    "Ctrl+wheel zooms only the active tab; Shift+click selects a range":
        "Ctrl+גלגלת מגדיל רק את הלשונית הפעילה; Shift+לחיצה בוחר טווח",
    "in the list and the checklist.":
        "ברשימה וברשימת הסימון.",
    "Right to left: Arabic and Hebrew mirror forms, dialogs and controls":
        "מימין לשמאל: בערבית ובעברית מתהפכים הטפסים, תיבות הדו-שיח והפקדים",
    "built in code. File text stays left to right.":
        "שנבנים בקוד. טקסט הקובץ נשאר משמאל לימין.",
    "The interface has 16 languages. Arabic and Hebrew are fully translated.":
        "הממשק כולל 16 שפות. הערבית והעברית מתורגמות במלואן.",
    "The language list shows a flag beside each name.":
        "רשימת השפות מציגה דגל ליד כל שם.",
    "In Arabic and Hebrew the file-list columns read from the right.":
        "בערבית ובעברית עמודות רשימת הקובץ נקראות מימין.",
    "The line number sits on the right. Text in each cell stays left to right.":
        "מספר השורה מופיע מימין. הטקסט בכל תא נשאר משמאל לימין.",
    "The language menu widens so a name is not cut off.":
        "תפריט השפות מתרחב כדי ששם לא ייחתך.",
    "Equal parts is on the toolbar, right after Merge files (Ctrl+Shift+P).":
        "חלקים שווים נמצא בסרגל הכלים, מיד אחרי מיזוג קבצים (Ctrl+Shift+P).",
    "It opens Split file into equal parts.":
        "הוא פותח את פיצול הקובץ לחלקים שווים.",
    "Hide the hit list (keeps the Find panel open)":
        "הסתרת רשימת התוצאות (לוח החיפוש נשאר פתוח)",
    "Show the hit list":
        "הצגת רשימת התוצאות",
    "In this mode, define N in \"Equal parts count\" and the app keeps full lines.":
        "במצב זה, יש להגדיר את N ב\"מספר חלקים שווים\" והיישום ישמור על שורות שלמות.",
    "Instant Open (Zero Scan) in %s. Total lines: %d.":
        "פתיחה מיידית (Zero Scan) תוך %s. סך השורות: %d.",
    "Python macro sample lines":
        "שורות דגימה למאקרו Python",
    "Samples are spread across selected rows, or across the whole file when nothing is selected.":
        "הדגימות מפוזרות בין השורות שנבחרו, או על פני כל הקובץ כשלא נבחר דבר.",
    "No session saved for this file yet. After you open it, use Session → Save session now (Ctrl+Alt+S).":
        "עדיין לא נשמרה הפעלה לקובץ זה. לאחר פתיחתו, יש להשתמש בהפעלה ← שמירת ההפעלה כעת (Ctrl+Alt+S).",
    "\"%s\" has a saved session. Open the file to restore cursor, bookmarks and filters.":
        "לקובץ \"%s\" יש הפעלה שמורה. פתיחת הקובץ תשחזר את הסמן, הסימניות והמסננים.",
    "Remaining: ~%s":
        "נותרו: ~%s",
    "Files: %d / %d":
        "קבצים: %d / %d",
    "Matches: %d":
        "התאמות: %d",
    "%d file(s) found":
        "נמצאו %d קבצים",
    "Listing files in the selected sources...":
        "מציג את הקבצים במקורות שנבחרו...",
    "Searching files (glob / grep)...":
        "מחפש בקבצים (glob / grep)...",
    "Added %d lines to the selection; %d selected in total.":
        "נוספו %d שורות לבחירה; סך הכול נבחרו %d.",
    "Invalid range. Enter one or more ranges between 1 and %d, for example 5-20; 200-400.":
        "טווח לא תקין. יש להזין טווח אחד או יותר בין 1 ל-%d, לדוגמה 5-20; 200-400.",
    "Line numbers are omitted because the selection exceeds %d lines.":
        "מספרי השורות הושמטו כי הבחירה חורגת מ-%d שורות.",
    "Select lines by range...":
        "בחירת שורות לפי טווח...",
    "Enter one or more 1-based line ranges from 1 to %d (for example 5-20; 200-400). Separate ranges with ; or ,. Existing selections are preserved.":
        "יש להזין טווח שורות אחד או יותר מ-1 עד %d (לדוגמה 5-20; 200-400). יש להפריד בין טווחים ב-; או ב-,. הבחירות הקיימות נשמרות.",
    "Select lines by range":
        "בחירת שורות לפי טווח",
    "Rust, Ruby, Kotlin, Swift":
        "Rust, Ruby, Kotlin, Swift",
    "Generated the same way (.rs, .rb, .kt, .swift), but not validated yet.":
        "נוצרים באותה דרך (.rs, .rb, .kt, .swift), אך עדיין אינם נבדקים.",
    "write a Rust function that reverses a string":
        "כתוב פונקציית Rust שהופכת מחרוזת",
    "Rust, Ruby, Kotlin, Swift and Delphi / Pascal are generated but not validated yet.":
        "קוד Rust, Ruby, Kotlin, Swift ו-Delphi / Pascal נוצר אך עדיין אינו נבדק.",
    "Close all %d open tabs?":
        "לסגור את כל %d הלשוניות הפתוחות?",
    "%d tab(s) from the last session were restored.":
        "שוחזרו %d לשוניות מההפעלה הקודמת.",
    "RECENT UPDATES (v3.0.5.275 – v3.0.5.280)":
        "עדכונים אחרונים (v3.0.5.275 – v3.0.5.280)",
    "RECENT FEATURES (v3.0.5.250 – v3.0.5.254)":
        "RECENT FEATURES (v3.0.5.250 – v3.0.5.254)",
})

_AR.update({
    "The full result will be shown in the script output panel. You can then save it to a file.":
        "سيتم عرض النتيجة الكاملة في لوحة إخراج البرنامج النصي. بعد ذلك يمكنك حفظها في ملف.",
})

_HE.update({
    "The full result will be shown in the script output panel. You can then save it to a file.":
        "התוצאה המלאה תוצג בפאנל הפלט של הסקריפט. לאחר מכן תוכל לשמור אותה בקובץ.",
})

# Keys that differ only in letter case share one runtime entry: keep them equal.
_AR.update({
    "OK": "موافق",
    "Ok": "موافق",
    "Replace": "استبدال",
    "replace": "استبدال",
})

# Keys that differ only in letter case share one runtime entry: keep them equal.
_HE.update({
    "OK": "אישור",
    "Ok": "אישור",
    "Replace": "החלפה",
    "replace": "החלפה",
    "Case Sensitive": "רגיש לרישיות",
    "Case sensitive": "רגיש לרישיות",
})

_AR.update({
    "Compare":
        "مقارنة",
    "First difference":
        "أول اختلاف",
    "Last difference":
        "آخر اختلاف",
    "Copy to the right":
        "نسخ إلى اليمين",
    "Copy to the left":
        "نسخ إلى اليسار",
    "Copy to the right and go to the next":
        "نسخ إلى اليمين والانتقال إلى التالي",
    "Copy to the left and go to the next":
        "نسخ إلى اليسار والانتقال إلى التالي",
    "Copy all differences to the right":
        "نسخ كل الاختلافات إلى اليمين",
    "Copy all differences to the left":
        "نسخ كل الاختلافات إلى اليسار",
    "Copy only the selected lines to the right":
        "نسخ الأسطر المحددة فقط إلى اليمين",
    "Copy only the selected lines to the left":
        "نسخ الأسطر المحددة فقط إلى اليسار",
    "Save left":
        "حفظ الأيسر",
    "Save right":
        "حفظ الأيمن",
    "Save a copy...":
        "حفظ نسخة...",
    "Swap sides":
        "تبديل الجانبين",
    "Show all lines":
        "إظهار كل الأسطر",
    "Show only differences":
        "إظهار الاختلافات فقط",
    "Save report...":
        "حفظ التقرير...",
    "Files compared before, similar files and files with history":
        "ملفات تمت مقارنتها سابقًا وملفات مشابهة وملفات لها سجل",
    "Compared before (list kept only on this computer)":
        "تمت مقارنتها سابقًا (القائمة محفوظة على هذا الكمبيوتر فقط)",
    "Similar files in the same folder":
        "ملفات مشابهة في المجلد نفسه",
    "Files with session history":
        "ملفات لها سجل جلسة",
    "No other version found":
        "لم يتم العثور على إصدار آخر",
    "Clear the list of compared files":
        "مسح قائمة الملفات التي تمت مقارنتها",
    "Compare whitespace":
        "مقارنة المسافات",
    "Ignore changes in the amount of whitespace":
        "تجاهل التغييرات في عدد المسافات",
    "Ignore all whitespace":
        "تجاهل كل المسافات",
    "Ignore blank lines":
        "تجاهل الأسطر الفارغة",
    "Ignore case":
        "تجاهل حالة الأحرف",
    "Ignore the line break type (CR LF / LF)":
        "تجاهل نوع فاصل الأسطر (CR LF / LF)",
    "Ignore numbers":
        "تجاهل الأرقام",
    "Ignore lines that match a regular expression...":
        "تجاهل الأسطر المطابقة لتعبير نمطي...",
    "Regular expression (empty = off):":
        "تعبير نمطي (فارغ = إيقاف):",
    "Invalid regular expression: %s":
        "تعبير نمطي غير صالح: %s",
    "Keep a .bak copy when saving":
        "الاحتفاظ بنسخة .bak عند الحفظ",
    "Comparing: %s%% (%s of %s), %s differences":
        "جارٍ المقارنة: %s%% (%s من %s)، %s اختلافات",
    "%s differences in %s lines":
        "%s اختلافات في %s أسطر",
    "The files are equal with the current options.":
        "الملفان متطابقان وفق الخيارات الحالية.",
    "Stopped at %s%%. Only the part already compared is shown.":
        "توقفت عند %s%%. يظهر الجزء الذي تمت مقارنته فقط.",
    "Difference %s of %s":
        "الاختلاف %s من %s",
    "Unsaved: left %d, right %d":
        "غير محفوظ: الأيسر %d، الأيمن %d",
    "Too many differences: neighboring ones were grouped.":
        "اختلافات كثيرة جدًا: تم تجميع المتجاورة منها.",
    "Writing: %s%%":
        "جارٍ الكتابة: %s%%",
    "Saved: %s":
        "تم الحفظ: %s",
    "Saved. Previous version: %s":
        "تم الحفظ. الإصدار السابق: %s",
    "Not found: %s":
        "غير موجود: %s",
    "%s equal lines hidden":
        "%s أسطر متطابقة مخفية",
    "Only the first %d lines were copied.":
        "تم نسخ أول %d أسطر فقط.",
    "The comparison has unsaved changes. Discard them?":
        "توجد في المقارنة تغييرات غير محفوظة. هل تريد تجاهلها؟",
    "Choose two different files.":
        "اختر ملفين مختلفين.",
    "There is a line longer than 512 MB. It cannot be compared.":
        "يوجد سطر أطول من 512 ميغابايت ولا يمكن مقارنته.",
    "This line cannot be edited here without losing data.":
        "لا يمكن تحرير هذا السطر هنا دون فقدان بيانات.",
})

_HE.update({
    "Compare":
        "השוואה",
    "First difference":
        "ההבדל הראשון",
    "Last difference":
        "ההבדל האחרון",
    "Copy to the right":
        "העתקה ימינה",
    "Copy to the left":
        "העתקה שמאלה",
    "Copy to the right and go to the next":
        "העתקה ימינה ומעבר לבא",
    "Copy to the left and go to the next":
        "העתקה שמאלה ומעבר לבא",
    "Copy all differences to the right":
        "העתקת כל ההבדלים ימינה",
    "Copy all differences to the left":
        "העתקת כל ההבדלים שמאלה",
    "Copy only the selected lines to the right":
        "העתקת השורות שנבחרו בלבד ימינה",
    "Copy only the selected lines to the left":
        "העתקת השורות שנבחרו בלבד שמאלה",
    "Save left":
        "שמירת השמאלי",
    "Save right":
        "שמירת הימני",
    "Save a copy...":
        "שמירת עותק...",
    "Swap sides":
        "החלפת הצדדים",
    "Show all lines":
        "הצגת כל השורות",
    "Show only differences":
        "הצגת ההבדלים בלבד",
    "Save report...":
        "שמירת דוח...",
    "Files compared before, similar files and files with history":
        "קבצים שהושוו בעבר, קבצים דומים וקבצים עם היסטוריה",
    "Compared before (list kept only on this computer)":
        "הושוו בעבר (הרשימה נשמרת רק במחשב זה)",
    "Similar files in the same folder":
        "קבצים דומים באותה תיקייה",
    "Files with session history":
        "קבצים עם היסטוריית הפעלה",
    "No other version found":
        "לא נמצאה גרסה אחרת",
    "Clear the list of compared files":
        "ניקוי רשימת הקבצים שהושוו",
    "Compare whitespace":
        "השוואת רווחים",
    "Ignore changes in the amount of whitespace":
        "התעלמות משינויים בכמות הרווחים",
    "Ignore all whitespace":
        "התעלמות מכל הרווחים",
    "Ignore blank lines":
        "התעלמות משורות ריקות",
    "Ignore case":
        "התעלמות מרישיות",
    "Ignore the line break type (CR LF / LF)":
        "התעלמות מסוג מעבר השורה (CR LF / LF)",
    "Ignore numbers":
        "התעלמות ממספרים",
    "Ignore lines that match a regular expression...":
        "התעלמות משורות התואמות לביטוי רגולרי...",
    "Regular expression (empty = off):":
        "ביטוי רגולרי (ריק = כבוי):",
    "Invalid regular expression: %s":
        "ביטוי רגולרי לא חוקי: %s",
    "Keep a .bak copy when saving":
        "שמירת עותק .bak בעת השמירה",
    "Comparing: %s%% (%s of %s), %s differences":
        "בהשוואה: %s%% (%s מתוך %s), %s הבדלים",
    "%s differences in %s lines":
        "%s הבדלים ב-%s שורות",
    "The files are equal with the current options.":
        "הקבצים זהים לפי האפשרויות הנוכחיות.",
    "Stopped at %s%%. Only the part already compared is shown.":
        "נעצר ב-%s%%. מוצג רק החלק שכבר הושווה.",
    "Difference %s of %s":
        "הבדל %s מתוך %s",
    "Unsaved: left %d, right %d":
        "לא נשמר: שמאל %d, ימין %d",
    "Too many differences: neighboring ones were grouped.":
        "יותר מדי הבדלים: הסמוכים קובצו יחד.",
    "Writing: %s%%":
        "בכתיבה: %s%%",
    "Saved: %s":
        "נשמר: %s",
    "Saved. Previous version: %s":
        "נשמר. הגרסה הקודמת: %s",
    "Not found: %s":
        "לא נמצא: %s",
    "%s equal lines hidden":
        "%s שורות זהות מוסתרות",
    "Only the first %d lines were copied.":
        "הועתקו רק %d השורות הראשונות.",
    "The comparison has unsaved changes. Discard them?":
        "בהשוואה יש שינויים שלא נשמרו. לבטל אותם?",
    "Choose two different files.":
        "יש לבחור שני קבצים שונים.",
    "There is a line longer than 512 MB. It cannot be compared.":
        "יש שורה ארוכה מ-512 מ\"ב. לא ניתן להשוות אותה.",
    "This line cannot be edited here without losing data.":
        "לא ניתן לערוך כאן את השורה בלי לאבד נתונים.",
})

_AR.update({
    "RECENT UPDATES (v3.0.5.291)":
        "التحديثات الأخيرة (v3.0.5.291)",
    "FastMerge: compares and merges two files of any size side by side, without loading them whole.":
        "FastMerge: تقارن وتدمج ملفين بأي حجم جنبًا إلى جنب دون تحميلهما بالكامل.",
    "It opens with the current file and its known versions. Copy blocks, selected lines or all differences.":
        "تُفتح مع الملف الحالي وإصداراته المعروفة. انسخ الكتل أو الأسطر المحددة أو كل الاختلافات.",
    "Nothing is written until you save. A failed or cancelled save keeps the original file.":
        "لا يُكتب أي شيء حتى تقوم بالحفظ. إذا فشل الحفظ أو أُلغي، يبقى الملف الأصلي كما هو.",
    "Save, report and find show the percentage and Cancel. Find is much faster on giant files.":
        "يعرض الحفظ والتقرير والبحث النسبة المئوية وزر الإلغاء. أصبح البحث أسرع بكثير في الملفات العملاقة.",
    "Instant Open: Python macros and Tail use the lines already counted in the background.":
        "الفتح الفوري: تستخدم وحدات ماكرو Python وميزة Tail الأسطر التي عُدّت بالفعل في الخلفية.",
    "Session history: the before/after view also works with a date filter.":
        "سجل الجلسة: يعمل عرض ما قبل التغيير وما بعده أيضًا مع عامل تصفية التاريخ.",
})

_HE.update({
    "RECENT UPDATES (v3.0.5.291)":
        "עדכונים אחרונים (v3.0.5.291)",
    "FastMerge: compares and merges two files of any size side by side, without loading them whole.":
        "FastMerge: משווה וממזגת זה לצד זה שני קבצים בכל גודל, בלי לטעון אותם במלואם.",
    "It opens with the current file and its known versions. Copy blocks, selected lines or all differences.":
        "נפתחת עם הקובץ הנוכחי והגרסאות הידועות שלו. אפשר להעתיק גושים, שורות נבחרות או את כל ההבדלים.",
    "Nothing is written until you save. A failed or cancelled save keeps the original file.":
        "דבר אינו נכתב עד לשמירה. אם השמירה נכשלת או מבוטלת, הקובץ המקורי נשאר כפי שהיה.",
    "Save, report and find show the percentage and Cancel. Find is much faster on giant files.":
        "השמירה, הדוח והחיפוש מציגים את האחוזים ואת לחצן הביטול. החיפוש בקבצים ענקיים מהיר הרבה יותר.",
    "Instant Open: Python macros and Tail use the lines already counted in the background.":
        "פתיחה מיידית: פקודות מאקרו של Python ו-Tail משתמשים בשורות שכבר נספרו ברקע.",
    "Session history: the before/after view also works with a date filter.":
        "היסטוריית ההפעלה: תצוגת לפני/אחרי פועלת גם עם מסנן תאריכים.",
})

_AR["compare and merge two files of any size"] = "مقارنة ودمج ملفين بأي حجم"
_HE["compare and merge two files of any size"] = "השוואה ומיזוג של שני קבצים בכל גודל"

_AR.update({
    "Main toolbar":
        "شريط الأدوات الرئيسي",
    "Move left":
        "نقل إلى اليسار",
    "Move right":
        "نقل إلى اليمين",
    "Move to the start":
        "نقل إلى البداية",
    "Move to the end":
        "نقل إلى النهاية",
    "Hide \"%s\"":
        "إخفاء \"%s\"",
    "Show or hide buttons":
        "إظهار الأزرار أو إخفاؤها",
    "Lock button positions":
        "قفل مواضع الأزرار",
    "Restore default toolbar...":
        "استعادة الشريط الافتراضي...",
    "Restore the default toolbar? All buttons are shown again, in the original order and unlocked.":
        "هل تريد استعادة الشريط الافتراضي؟ ستظهر كل الأزرار مجددًا بترتيبها الأصلي ومن دون قفل.",
    "Main toolbar: drag a button to change its place. Right-click to move, hide, lock or restore the default.":
        "شريط الأدوات الرئيسي: اسحب زرًا لتغيير مكانه. انقر بالزر الأيمن للنقل أو الإخفاء أو القفل أو استعادة الوضع الافتراضي.",
})

_HE.update({
    "Main toolbar":
        "סרגל הכלים הראשי",
    "Move left":
        "הזזה שמאלה",
    "Move right":
        "הזזה ימינה",
    "Move to the start":
        "העברה להתחלה",
    "Move to the end":
        "העברה לסוף",
    "Hide \"%s\"":
        "הסתרת \"%s\"",
    "Show or hide buttons":
        "הצגה או הסתרה של לחצנים",
    "Lock button positions":
        "נעילת מיקום הלחצנים",
    "Restore default toolbar...":
        "שחזור סרגל ברירת המחדל...",
    "Restore the default toolbar? All buttons are shown again, in the original order and unlocked.":
        "לשחזר את סרגל ברירת המחדל? כל הלחצנים יוצגו שוב, בסדר המקורי וללא נעילה.",
    "Main toolbar: drag a button to change its place. Right-click to move, hide, lock or restore the default.":
        "סרגל הכלים הראשי: גררו לחצן כדי לשנות את מקומו. לחצו לחיצה ימנית כדי להזיז, להסתיר, לנעול או לשחזר את ברירת המחדל.",
})

_AR.update({
    "The content has %d lines.":
        "يحتوي المحتوى على %d من الأسطر.",
    "Yes = save them as separate lines, starting at line %d. The lines below move down.":
        "نعم = الحفظ كأسطر منفصلة بدءًا من السطر %d. تنتقل الأسطر التالية إلى أسفل.",
    "No = join everything into a single line.":
        "لا = دمج الكل في سطر واحد.",
    "Cancel = keep editing.":
        "إلغاء = متابعة التحرير.",
})

_HE.update({
    "The content has %d lines.":
        "התוכן כולל %d שורות.",
    "Yes = save them as separate lines, starting at line %d. The lines below move down.":
        "כן = שמירה כשורות נפרדות, החל משורה %d. השורות שמתחת יירדו למטה.",
    "No = join everything into a single line.":
        "לא = איחוד הכול לשורה אחת.",
    "Cancel = keep editing.":
        "ביטול = המשך עריכה.",
})

_AR.update({
    "Go to beginning":
        "العودة إلى البداية",
    "Start over from the first match in the file":
        "البدء من جديد من أول تطابق في الملف",
    "Go back to the first filtered line":
        "العودة إلى أول سطر تمت تصفيته",
})

_HE.update({
    "Go to beginning":
        "חזרה להתחלה",
    "Start over from the first match in the file":
        "התחלה מחדש מההתאמה הראשונה בקובץ",
    "Go back to the first filtered line":
        "חזרה לשורה המסוננת הראשונה",
})

_AR.update({
    "Where to save":
        "مكان الحفظ",
    "Output folder:":
        "مجلد الإخراج:",
    "Empty: same folder as the source file.":
        "فارغ: نفس مجلد الملف المصدر.",
    "Quick choices:":
        "خيارات سريعة:",
    "Free space":
        "المساحة الفارغة",
    "Result size":
        "حجم النتيجة",
    "Result lines":
        "أسطر النتيجة",
    "Save the result to a new file (the original does not change)":
        "حفظ النتيجة في ملف جديد (لا يتغير الأصل)",
    "The folder does not exist:":
        "المجلد غير موجود:",
    "How to split":
        "طريقة التقسيم",
    "Equal parts, by number of lines":
        "أجزاء متساوية حسب عدد الأسطر",
    "Equal parts, by size":
        "أجزاء متساوية حسب الحجم",
    "Maximum size of each part":
        "الحجم الأقصى لكل جزء",
    "Maximum lines in each part":
        "الحد الأقصى للأسطر في كل جزء",
    "Repeat the first line (column names) in every part":
        "تكرار السطر الأول (أسماء الأعمدة) في كل جزء",
    "Exact copy: joining the parts gives back the same file, byte by byte":
        "نسخة مطابقة: ضم الأجزاء يعيد الملف نفسه بايتًا ببايت",
    "A line is never cut in the middle, so the sizes may vary a little.":
        "لا يُقطع السطر من منتصفه أبدًا، لذلك قد تختلف الأحجام قليلًا.",
    "The number of parts is known after counting the lines (use Preview).":
        "يُعرف عدد الأجزاء بعد عدّ الأسطر (استخدم المعاينة).",
    "Size of each part":
        "حجم كل جزء",
    "%d part file(s) of a previous split are in this folder and will be replaced.":
        "يوجد في هذا المجلد %d من ملفات الأجزاء من تقسيم سابق وسيتم استبدالها.",
    "This would create %d files; the maximum is %d. Choose larger parts.":
        "سينشئ هذا %d ملفًا؛ الحد الأقصى هو %d. اختر أجزاء أكبر.",
    "Do not copy the first line of the source (column names)":
        "عدم نسخ السطر الأول من المصدر (أسماء الأعمدة)",
    "Add the line break that is missing between the two files":
        "إضافة فاصل الأسطر الناقص بين الملفين",
    "The files use different encodings (%s and %s): accented letters may look wrong in the result.":
        "يستخدم الملفان ترميزين مختلفين (%s و%s): قد تظهر بعض الأحرف بشكل خاطئ في النتيجة.",
    "1) Enter the line number  2) Edit the content  3) Check the list  4) Merge":
        "1) أدخل رقم السطر  2) عدّل المحتوى  3) راجع القائمة  4) ادمج",
    "Line to replace":
        "السطر المراد استبداله",
    "Lines in the list":
        "الأسطر في القائمة",
    "Current content":
        "المحتوى الحالي",
    "New content":
        "المحتوى الجديد",
    "Load current content":
        "تحميل المحتوى الحالي",
    "Changed":
        "تم تغييره",
    "No change":
        "دون تغيير",
    "Past the end of the file":
        "بعد نهاية الملف",
    "%d line(s) are past the end of the file (%s lines): blank lines will be created up to them.":
        "يوجد %d من الأسطر بعد نهاية الملف (%s سطر): ستُنشأ أسطر فارغة حتى تلك الأسطر.",
    "%d line(s) imported, %d ignored.":
        "تم استيراد %d من الأسطر وتجاهل %d.",
    "Import and export use one line of text per change: number, colon and the new content (12: new text).":
        "يستخدم الاستيراد والتصدير سطرًا نصيًا لكل تغيير: الرقم ثم نقطتان ثم المحتوى الجديد (12: نص جديد).",
    "Review this FastFile setup: %s. Do not run it. Explain the result and the relevant risks. Reply in the language of this request.\r\n%s":
        "راجع إعداد FastFile هذا: %s. لا تنفّذ العملية. اشرح النتيجة والمخاطر المهمة. أجب بهذه اللغة.\r\n%s",
})

_HE.update({
    "Where to save":
        "היכן לשמור",
    "Output folder:":
        "תיקיית פלט:",
    "Empty: same folder as the source file.":
        "ריק: אותה תיקייה של קובץ המקור.",
    "Quick choices:":
        "בחירות מהירות:",
    "Free space":
        "שטח פנוי",
    "Result size":
        "גודל התוצאה",
    "Result lines":
        "שורות בתוצאה",
    "Save the result to a new file (the original does not change)":
        "שמירת התוצאה בקובץ חדש (המקור אינו משתנה)",
    "The folder does not exist:":
        "התיקייה אינה קיימת:",
    "How to split":
        "אופן הפיצול",
    "Equal parts, by number of lines":
        "חלקים שווים לפי מספר שורות",
    "Equal parts, by size":
        "חלקים שווים לפי גודל",
    "Maximum size of each part":
        "גודל מרבי לכל חלק",
    "Maximum lines in each part":
        "מספר שורות מרבי בכל חלק",
    "Repeat the first line (column names) in every part":
        "חזרה על השורה הראשונה (שמות העמודות) בכל חלק",
    "Exact copy: joining the parts gives back the same file, byte by byte":
        "עותק מדויק: איחוד החלקים מחזיר את אותו קובץ, בית אחר בית",
    "A line is never cut in the middle, so the sizes may vary a little.":
        "שורה לעולם אינה נחתכת באמצע, ולכן הגדלים עשויים להשתנות מעט.",
    "The number of parts is known after counting the lines (use Preview).":
        "מספר החלקים ידוע לאחר ספירת השורות (השתמשו בתצוגה המקדימה).",
    "Size of each part":
        "גודל כל חלק",
    "%d part file(s) of a previous split are in this folder and will be replaced.":
        "בתיקייה זו יש %d קובצי חלקים מפיצול קודם, והם יוחלפו.",
    "This would create %d files; the maximum is %d. Choose larger parts.":
        "פעולה זו תיצור %d קבצים; המרבי הוא %d. בחרו חלקים גדולים יותר.",
    "Do not copy the first line of the source (column names)":
        "לא להעתיק את השורה הראשונה של המקור (שמות העמודות)",
    "Add the line break that is missing between the two files":
        "הוספת מעבר השורה החסר בין שני הקבצים",
    "The files use different encodings (%s and %s): accented letters may look wrong in the result.":
        "הקבצים בקידודים שונים (%s ו-%s): ייתכן שחלק מהאותיות יוצגו באופן שגוי בתוצאה.",
    "1) Enter the line number  2) Edit the content  3) Check the list  4) Merge":
        "1) הזינו את מספר השורה  2) ערכו את התוכן  3) בדקו את הרשימה  4) מזגו",
    "Line to replace":
        "שורה להחלפה",
    "Lines in the list":
        "שורות ברשימה",
    "Current content":
        "תוכן נוכחי",
    "New content":
        "תוכן חדש",
    "Load current content":
        "טעינת התוכן הנוכחי",
    "Changed":
        "השתנתה",
    "No change":
        "ללא שינוי",
    "Past the end of the file":
        "אחרי סוף הקובץ",
    "%d line(s) are past the end of the file (%s lines): blank lines will be created up to them.":
        "%d שורות נמצאות אחרי סוף הקובץ (%s שורות): ייווצרו שורות ריקות עד אליהן.",
    "%d line(s) imported, %d ignored.":
        "יובאו %d שורות, %d לא נכללו.",
    "Import and export use one line of text per change: number, colon and the new content (12: new text).":
        "ייבוא וייצוא משתמשים בשורת טקסט אחת לכל שינוי: מספר, נקודתיים והתוכן החדש (12: טקסט חדש).",
    "Review this FastFile setup: %s. Do not run it. Explain the result and the relevant risks. Reply in the language of this request.\r\n%s":
        "בדוק את ההגדרה הזו של FastFile: %s. אל תבצע את הפעולה. הסבר את התוצאה ואת הסיכונים החשובים. השב בשפה זו.\r\n%s",
})

_AR.update({
    "Always open without asking":
        "الفتح دائمًا دون سؤال",
    "Ask before opening the chosen file":
        "السؤال قبل فتح الملف المختار",
    "Open the typed path":
        "فتح المسار المكتوب",
    "Pin to the top of the list":
        "تثبيت في أعلى القائمة",
    "Unpin from the top of the list":
        "إلغاء التثبيت من أعلى القائمة",
})

_HE.update({
    "Always open without asking":
        "לפתוח תמיד בלי לשאול",
    "Ask before opening the chosen file":
        "לשאול לפני פתיחת הקובץ שנבחר",
    "Open the typed path":
        "פתיחת הנתיב שהוקלד",
    "Pin to the top of the list":
        "הצמדה לראש הרשימה",
    "Unpin from the top of the list":
        "ביטול ההצמדה לראש הרשימה",
})

_AR.update({
    "More options":
        "خيارات أخرى",
    "Duplicate":
        "إنشاء نسخة",
    "Rename...":
        "إعادة التسمية...",
    "Compare in FastMerge":
        "المقارنة في FastMerge",
    "Move to Recycle Bin...":
        "نقل إلى سلة المحذوفات...",
    "Ask about the content (AI agent)":
        "السؤال عن المحتوى (وكيل الذكاء الاصطناعي)",
    "New file name:":
        "اسم الملف الجديد:",
    "This file name is not valid. Type only the name, without \\ / : * ? \" < > |":
        "اسم الملف غير صالح. اكتب الاسم فقط، بدون \\ / : * ? \" < > |",
    "There is already a file or folder with this name: %s":
        "يوجد ملف أو مجلد بهذا الاسم: %s",
    "This file is open in FastFile. Open another file before deleting it.":
        "هذا الملف مفتوح في FastFile. افتح ملفًا آخر قبل حذفه.",
    "Move this file to the Recycle Bin? %s":
        "هل تريد نقل هذا الملف إلى سلة المحذوفات؟ %s",
    "Creating the copy:":
        "جارٍ إنشاء النسخة:",
    "Copy created: %s":
        "تم إنشاء النسخة: %s",
    "Can I open it now?":
        "هل أفتحه الآن؟",
    "It was not possible to finish: %s":
        "تعذر إتمام العملية: %s",
    "What do you want to do with this file?":
        "ماذا تريد أن تفعل بهذا الملف؟",
    "Only your message and the name and size of the file go to the AI, never the content.":
        "تُرسل إلى الذكاء الاصطناعي رسالتك واسم الملف وحجمه فقط، ولا يُرسل المحتوى أبدًا.",
    "Tell me what to do with this file. For example: rename to \"%s\".":
        "اكتب ما تريد فعله بهذا الملف. مثال: إعادة تسمية إلى \"%s\".",
    "You":
        "أنت",
    "OK, renaming to \"%s\".":
        "حسنًا، جارٍ تغيير الاسم إلى \"%s\".",
    "Done. The file is now called \"%s\".":
        "تم. اسم الملف الآن \"%s\".",
    "OK, creating the copy.":
        "حسنًا، جارٍ إنشاء النسخة.",
    "What is the new name?":
        "ما الاسم الجديد؟",
    "Rename to \"%s\"?":
        "هل تريد تغيير الاسم إلى \"%s\"؟",
    "I did not understand. I can open, rename, duplicate, compare, split or merge this file, show its history or folder, or move it to the Recycle Bin.":
        "لم أفهم. يمكنني فتح هذا الملف أو إعادة تسميته أو نسخه أو مقارنته أو تقسيمه أو دمجه، أو عرض سجله أو مجلده، أو نقله إلى سلة المحذوفات.",
    "Cancelled. Nothing was changed.":
        "تم الإلغاء. لم يتغير شيء.",
    "Done.":
        "تم.",
    "OK. Anything else with this file?":
        "حسنًا. هل من شيء آخر بخصوص هذا الملف؟",
    "What is in the file %s? Summarize it.":
        "ماذا يوجد في الملف %s؟ لخّصه.",
    "Copied to: %s":
        "نُسخ إلى: %s",
    "Created as a copy of: %s":
        "أُنشئ كنسخة من: %s",
    "Renamed. Previous name: %s":
        "تم تغيير الاسم. الاسم السابق: %s",
})

_HE.update({
    "More options":
        "אפשרויות נוספות",
    "Duplicate":
        "שכפול",
    "Rename...":
        "שינוי שם...",
    "Compare in FastMerge":
        "השוואה ב-FastMerge",
    "Move to Recycle Bin...":
        "העברה לסל המיחזור...",
    "Ask about the content (AI agent)":
        "שאלה על התוכן (סוכן AI)",
    "New file name:":
        "שם הקובץ החדש:",
    "This file name is not valid. Type only the name, without \\ / : * ? \" < > |":
        "שם הקובץ אינו תקין. יש להקליד רק את השם, ללא \\ / : * ? \" < > |",
    "There is already a file or folder with this name: %s":
        "כבר יש קובץ או תיקייה בשם הזה: %s",
    "This file is open in FastFile. Open another file before deleting it.":
        "הקובץ פתוח ב-FastFile. יש לפתוח קובץ אחר לפני מחיקתו.",
    "Move this file to the Recycle Bin? %s":
        "להעביר את הקובץ לסל המיחזור? %s",
    "Creating the copy:":
        "יוצר עותק:",
    "Copy created: %s":
        "העותק נוצר: %s",
    "Can I open it now?":
        "לפתוח אותו עכשיו?",
    "It was not possible to finish: %s":
        "לא ניתן להשלים: %s",
    "What do you want to do with this file?":
        "מה לעשות עם הקובץ?",
    "Only your message and the name and size of the file go to the AI, never the content.":
        "רק ההודעה, שם הקובץ וגודלו נשלחים ל-AI, אף פעם לא התוכן.",
    "Tell me what to do with this file. For example: rename to \"%s\".":
        "אפשר לכתוב מה לעשות עם הקובץ. לדוגמה: שינוי שם ל-\"%s\".",
    "You":
        "אתם",
    "OK, renaming to \"%s\".":
        "בסדר, משנה את השם ל-\"%s\".",
    "Done. The file is now called \"%s\".":
        "בוצע. שם הקובץ כעת \"%s\".",
    "OK, creating the copy.":
        "בסדר, יוצר עותק.",
    "What is the new name?":
        "מה השם החדש?",
    "Rename to \"%s\"?":
        "לשנות את השם ל-\"%s\"?",
    "I did not understand. I can open, rename, duplicate, compare, split or merge this file, show its history or folder, or move it to the Recycle Bin.":
        "לא הבנתי. אפשר לפתוח את הקובץ, לשנות את שמו, לשכפל, להשוות, לפצל או למזג אותו, להציג את ההיסטוריה או התיקייה שלו, או להעביר אותו לסל המיחזור.",
    "Cancelled. Nothing was changed.":
        "בוטל. דבר לא השתנה.",
    "Done.":
        "בוצע.",
    "OK. Anything else with this file?":
        "בסדר. עוד משהו עם הקובץ הזה?",
    "What is in the file %s? Summarize it.":
        "מה יש בקובץ %s? נא לסכם.",
    "Copied to: %s":
        "הועתק אל: %s",
    "Created as a copy of: %s":
        "נוצר כעותק של: %s",
    "Renamed. Previous name: %s":
        "השם שונה. השם הקודם: %s",
})

_AR.update({
    "Duplicate, rename, compare, split, merge and other actions for this file. Right-clicking the row opens the same menu.":
        "تكرار هذا الملف وإعادة تسميته ومقارنته وتقسيمه ودمجه وإجراءات أخرى. النقر بالزر الأيمن على الصف يفتح القائمة نفسها.",
    "Ask in your own words: rename, duplicate, compare or find out what is in the file.":
        "اطلب بكلماتك: إعادة التسمية أو التكرار أو المقارنة أو معرفة ما في الملف.",
    "Opens the folder where this file is stored.":
        "يفتح المجلد الذي حُفظ فيه هذا الملف.",
    "The file stays at the top of the list, even after you open others.":
        "يبقى الملف في أعلى القائمة حتى بعد فتح ملفات أخرى.",
    "The file leaves the top and stays in the list with the others.":
        "يغادر الملف أعلى القائمة ويبقى فيها مع بقية الملفات.",
})

_HE.update({
    "Duplicate, rename, compare, split, merge and other actions for this file. Right-clicking the row opens the same menu.":
        "שכפול, שינוי שם, השוואה, פיצול, מיזוג ופעולות נוספות לקובץ זה. לחיצה ימנית על השורה פותחת את אותו תפריט.",
    "Ask in your own words: rename, duplicate, compare or find out what is in the file.":
        "אפשר לבקש במילים שלך: שינוי שם, שכפול, השוואה או בירור מה יש בקובץ.",
    "Opens the folder where this file is stored.":
        "פותח את התיקייה שבה שמור קובץ זה.",
    "The file stays at the top of the list, even after you open others.":
        "הקובץ נשאר בראש הרשימה, גם אחרי פתיחת קבצים אחרים.",
    "The file leaves the top and stays in the list with the others.":
        "הקובץ יורד מראש הרשימה ונשאר בה עם שאר הקבצים.",
})

OVERRIDES = {
    "ar": {**_AR, **_NAMES_AR},
    "he": {**_HE, **_NAMES_HE},
}
