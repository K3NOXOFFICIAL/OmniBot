// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get memoryShortRetention =>
      'تبقى الذكريات قصيرة المدى على هذا الجهاز دون انتهاء صلاحية تلقائي. اضغط مطولاً على أي عنصر لحذفه أو حدد عدة عناصر لحذفها.';

  @override
  String get memoryShortDeleteConfirm => 'حذف الذكريات قصيرة المدى؟';

  @override
  String get memoryShortDeleteScope =>
      'يحذف نهائياً العناصر المحددة قصيرة المدى وفهرس البحث الخاص بها فقط. يتم الاحتفاظ بسجل المحادثات والملاحظات السريعة الأصلية والذكريات طويلة المدى المستخلصة وسياق المحادثة الحالي.';

  @override
  String get memoryShortDeleteFailed =>
      'لم يكتمل الحذف. تم تحديث القائمة؛ حدد العناصر مرة أخرى وأعد المحاولة.';

  @override
  String get memoryShortDeleted => 'تم حذف الذكريات قصيرة المدى';

  @override
  String get appName => 'Omnibot';

  @override
  String get brandName => 'Omnibot';

  @override
  String get brandNameEnglish => 'Omnibot';

  @override
  String get commonLoading => 'جارٍ التحميل';

  @override
  String get homeDrawerSearchHint => 'بحث';

  @override
  String get homeDrawerClearSearch => 'مسح البحث';

  @override
  String get themeModeTitle => 'وضع المظهر';

  @override
  String get themeModeSubtitle =>
      'التبديل بين المظهر الفاتح أو الداكن أو مظهر النظام';

  @override
  String get themeModeLight => 'فاتح';

  @override
  String get themeModeDark => 'داكن';

  @override
  String get themeModeSystem => 'النظام';

  @override
  String get themePresetTitle => 'سمة جاهزة';

  @override
  String get themePresetSubtitle => 'مظهر كامل للوضعين الفاتح والداكن';

  @override
  String get themePresetOriginal => 'الأصلي';

  @override
  String get themePresetTrueBlack => 'أسود خالص';

  @override
  String get themePresetPink => 'وردي';

  @override
  String get themePresetOcean => 'محيط';

  @override
  String get themePresetForest => 'غابة';

  @override
  String get themePresetSunset => 'غروب';

  @override
  String get themeAccentTitle => 'لون التمييز';

  @override
  String get themeAccentSubtitle => 'يتكيف السطوع ليبقى النص مقروءًا';

  @override
  String get themeAccentHexLabel => 'لون سداسي عشري';

  @override
  String get themeAccentHexError => 'أدخل 6 خانات سداسية عشرية، مثل #2C7FEB';

  @override
  String get themeResetTitle => 'إعادة السمة إلى الافتراضي';

  @override
  String get lookTextScaleTitle => 'حجم نص الواجهة';

  @override
  String get lookTextScaleSubtitle =>
      'يغيّر حجم كل نصوص التطبيق إضافةً إلى حجم خط أندرويد';

  @override
  String get lookSpacingTitle => 'تباعد الرسائل';

  @override
  String get lookSpacingSubtitle => 'المسافة بين رسائل المحادثة';

  @override
  String get lookSpacingComfortable => 'مريح';

  @override
  String get lookSpacingCompact => 'مضغوط';

  @override
  String get lookBubbleRadiusTitle => 'زوايا الفقاعات';

  @override
  String get lookBubbleRadiusSubtitle => 'استدارة زوايا رسائلك';

  @override
  String get lookCodeSizeTitle => 'حجم نص كتل الشيفرة';

  @override
  String get lookCodeSizeSubtitle => 'نسبةً إلى حجم نص المحادثة';

  @override
  String get lookShowTokensTitle => 'إظهار استهلاك الرموز';

  @override
  String get lookShowTokensSubtitle =>
      'أعداد الإدخال والإخراج والتخزين المؤقت أسفل الإجابات';

  @override
  String get lookShowTimesTitle => 'إظهار أوقات الإجابات';

  @override
  String get lookShowTimesSubtitle => 'المدة ووقت الانتهاء أسفل الإجابات';

  @override
  String get lookResetTitle => 'إعادة النص ومظهر المحادثة إلى الافتراضي';

  @override
  String get languageTitle => 'اللغة';

  @override
  String get languageSubtitle =>
      'اختر لغة عرض واجهة التطبيق وموجهات الوكيل ونصوص الأدوات';

  @override
  String get languageFollowSystem => 'النظام';

  @override
  String get languageZhHans => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePortugueseBr => 'Português (Brasil)';

  @override
  String get languageArabic => 'العربية';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsSectionModelMemory => 'النماذج والذاكرة';

  @override
  String get settingsSectionServiceEnvironment => 'الخدمات والبيئة';

  @override
  String get settingsSectionExperienceAppearance => 'التجربة والمظهر';

  @override
  String get settingsSectionPermissionInfo => 'الأذونات والمعلومات';

  @override
  String get settingsModelProviderTitle => 'مزودو النماذج';

  @override
  String get settingsModelProviderSubtitle =>
      'إعداد نقاط نهاية النماذج ومفاتيح API وقوائم النماذج';

  @override
  String get settingsSceneModelTitle => 'إعداد نماذج المشاهد';

  @override
  String get settingsSceneModelSubtitle =>
      'ربط النماذج حسب المشهد واستخدام النموذج الافتراضي للمشاهد غير المرتبطة';

  @override
  String get settingsWorkspaceMemoryTitle => 'ذاكرة مساحة العمل';

  @override
  String get settingsWorkspaceMemoryLoading => 'جارٍ التحميل...';

  @override
  String get settingsWorkspaceMemoryEnabled =>
      'تم تفعيل ذاكرة مساحة العمل (البحث بالمتجهات متاح)';

  @override
  String get settingsWorkspaceMemoryLexical =>
      'استخدام ذاكرة مساحة العمل (البحث المعجمي حالياً)';

  @override
  String get settingsMcpToolsTitle => 'أدوات MCP';

  @override
  String get settingsMcpToolsSubtitle =>
      'إضافة خدمات MCP البعيدة وتفعيلها وإدارتها';

  @override
  String get settingsLocalServiceTitle => 'الخدمة المحلية';

  @override
  String get settingsLocalServiceSubtitle =>
      'الوصول إلى Omnibot MCP وWebChat عبر شبكتك المحلية';

  @override
  String get settingsAlpineTitle => 'بيئة الطرفية';

  @override
  String get settingsAlpineSubtitle =>
      'اختيار وإدارة نظام الطرفية المدمج Alpine أو Ubuntu';

  @override
  String get settingsHideRecentsTitle => 'الإخفاء من التطبيقات الحديثة';

  @override
  String get settingsHideRecentsSubtitle =>
      'إخفاء التطبيق من قائمة المهام الحديثة عند التفعيل';

  @override
  String get settingsAssistantTitle => 'المساعد الرقمي الافتراضي';

  @override
  String get settingsAssistantSubtitle =>
      'تشغيل المساعد الصوتي بإيماءة النظام أو الزر';

  @override
  String get settingsAssistantSelected => 'محدد';

  @override
  String get settingsAssistantNotSelected => 'غير محدد';

  @override
  String get settingsAssistantNote =>
      'يمنح Android المساعد الرقمي الافتراضي أذونات الرسائل القصيرة وسجل المكالمات. لا تتوفر كلمة تنبيه صوتية.';

  @override
  String get settingsAssistantOpenFailed =>
      'تعذر فتح إعدادات المساعد في النظام';

  @override
  String get settingsRecentConversationsOnlyTitle =>
      'عرض محادثات آخر 7 أيام فقط';

  @override
  String get settingsRecentConversationsOnlySubtitle =>
      'أرشفة المحادثات التي لم تُحدَّث لأكثر من 7 أيام تلقائياً لتسريع الشريط الجانبي';

  @override
  String get settingsAlarmTitle => 'إعدادات المنبه';

  @override
  String get settingsAlarmSubtitle =>
      'إعداد نغمة الرنين الافتراضية أو ملف mp3 محلي أو رابط mp3';

  @override
  String get settingsAppearanceTitle => 'المظهر';

  @override
  String get settingsAppearanceSubtitle =>
      'إعداد وضع المظهر واللغة والخلفية المشتركة وحجم خط المحادثة ولون النص';

  @override
  String get settingsVibrationTitle => 'الاهتزاز التفاعلي';

  @override
  String get settingsVibrationSubtitle =>
      'استخدام الاهتزاز للإشارة إلى تقدم المهمة أثناء التنفيذ';

  @override
  String get settingsIndependentSendButtonTitle => 'زر إرسال مستقل';

  @override
  String get settingsIndependentSendButtonSubtitle =>
      'عند التفعيل، ينشئ مفتاح Enter سطراً جديداً؛ وعند التعطيل، يرسل الرسالة مباشرة';

  @override
  String get settingsHabitualHandTitle => 'اليد المفضلة';

  @override
  String get settingsHabitualHandSubtitle =>
      'يغيّر اتجاه السحب لقوائم سجل المحادثات';

  @override
  String get settingsHabitualHandLeft => 'اليسار';

  @override
  String get settingsHabitualHandRight => 'اليمين';

  @override
  String get settingsAboutTitle => 'حول Omnibot';

  @override
  String get settingsHideRecentsFailed =>
      'فشل تحديث خيار الإخفاء من التطبيقات الحديثة';

  @override
  String get settingsSaveFailed => 'فشل حفظ الإعدادات';

  @override
  String settingsMcpEnabledToast(Object endpoint) {
    return 'تم تفعيل MCP: $endpoint';
  }

  @override
  String get settingsMcpDisabledToast => 'تم تعطيل MCP';

  @override
  String get settingsMcpToggleFailed => 'فشل تبديل حالة MCP';

  @override
  String get settingsCopiedAddress => 'تم نسخ العنوان';

  @override
  String get settingsCopiedToken => 'تم نسخ الرمز';

  @override
  String get settingsTokenRefreshed => 'تم تحديث الرمز';

  @override
  String get settingsTokenRefreshFailed => 'فشل تحديث الرمز';

  @override
  String get settingsMcpLocalService => 'الخدمة المحلية';

  @override
  String get settingsWebUiFirstUse =>
      'بعد تنزيل واجهة الويب لأول مرة، يمكنك فتحها على الشبكة المحلية دون إنترنت.';

  @override
  String get settingsWebUiPreparing => 'جارٍ تجهيز واجهة الويب';

  @override
  String get settingsWebUiDownloading => 'جارٍ تنزيل واجهة الويب';

  @override
  String get settingsWebUiVerifying => 'جارٍ التحقق من واجهة الويب';

  @override
  String get settingsWebUiReady => 'واجهة الويب جاهزة';

  @override
  String get settingsWebUiOffline => 'متاحة على شبكتك المحلية دون إنترنت.';

  @override
  String get settingsWebUiFailed => 'تعذر تنزيل واجهة الويب أو التحقق منها';

  @override
  String get settingsWebUiRetryHint =>
      'تحقق من الاتصال ومساحة التخزين أو غيّر مصدر تنزيل حزمة التطبيق.';

  @override
  String get settingsWebUiPrevious => 'لا يزال الإصدار المحفوظ متاحًا.';

  @override
  String get settingsMcpAddress => 'العنوان';

  @override
  String get settingsMcpToken => 'الرمز';

  @override
  String get settingsNotGenerated => 'غير مُنشأ';

  @override
  String get settingsCopyAddress => 'نسخ العنوان';

  @override
  String get settingsCopyToken => 'نسخ الرمز';

  @override
  String get settingsRefreshToken => 'تحديث الرمز';

  @override
  String get settingsSetToken => 'تعيين الرمز';

  @override
  String get settingsTokenHint => 'أدخل رمزًا جديدًا';

  @override
  String get settingsTokenNotice =>
      'استخدم سلسلة عشوائية طويلة. ستحتاج الأجهزة إلى إعادة الاتصال بالرمز الجديد.';

  @override
  String get settingsTokenInvalid =>
      'استخدم أحرفًا إنجليزية أو أرقامًا أو ‎- . _ ~ + /‎، وعلامة = في النهاية فقط.';

  @override
  String get settingsTokenSaved => 'تم حفظ الرمز';

  @override
  String get dialogSave => 'حفظ';

  @override
  String get settingsShowToken => 'إظهار الرمز';

  @override
  String get settingsHideToken => 'إخفاء الرمز';

  @override
  String get settingsMcpSecurityNotice =>
      'استخدم خدمة MCP المحلية على نفس الشبكة المحلية باستخدام Authorization: Bearer <Token>، وتجنب كشف العنوان أو الرمز على الإنترنت العام.';

  @override
  String get settingsInstalledAppsPermissionFailed =>
      'فشل طلب إذن التطبيقات المثبتة';

  @override
  String get appearanceTitle => 'المظهر';

  @override
  String get appearanceAppIconTitle => 'أيقونة التطبيق';

  @override
  String get appearanceAppIconSubtitle =>
      'تغيير أيقونة المشغل ورسوم البداية والأيقونة داخل التطبيق معاً.';

  @override
  String get appearanceAppIconSparkle => 'بريق الذكاء الاصطناعي';

  @override
  String get appearanceAppIconDot => 'النقطة الحية';

  @override
  String get appearanceAppIconCursor => 'مؤشر الطرفية';

  @override
  String get appearanceAppIconWave => 'موجة الاستماع';

  @override
  String get appearanceAppIconOpen => 'الحلقة المفتوحة';

  @override
  String get appearanceAppIconClassic => 'الأذن الكلاسيكية';

  @override
  String get appearanceAppIconDefault => 'افتراضي';

  @override
  String get appearanceAppIconUpdateFailed =>
      'تعذر تغيير أيقونة التطبيق. حاول مرة أخرى.';

  @override
  String get appearanceAutoSaving => 'جارٍ حفظ التغييرات…';

  @override
  String get appearanceAutosaveHint => 'يتم حفظ التغييرات تلقائياً';

  @override
  String get appearanceBackgroundSource => 'مصدر الخلفية';

  @override
  String get appearancePreview => 'معاينة';

  @override
  String get appearanceAdjustments => 'التعديلات';

  @override
  String get appearancePreviewChat => 'المحادثة';

  @override
  String get appearancePreviewWorkspace => 'مساحة العمل';

  @override
  String get appearanceEnableBackground => 'تفعيل صورة الخلفية';

  @override
  String get appearanceEnableBackgroundSubtitle =>
      'تطبيقها على صفحتي المحادثة ومساحة العمل والحفظ تلقائياً';

  @override
  String get appearanceSourceLocal => 'صورة محلية';

  @override
  String get appearanceSourceRemote => 'رابط صورة';

  @override
  String get appearanceNoLocalImage => 'لم يتم اختيار صورة محلية بعد';

  @override
  String get appearancePickImage => 'اختيار صورة';

  @override
  String get appearanceRepickImage => 'اختيار مجدداً';

  @override
  String get appearanceRemoteImageUrl => 'رابط الصورة';

  @override
  String get appearanceRemoteImageUrlHint =>
      'https://example.com/background.jpg';

  @override
  String get appearanceBackgroundBlur => 'ضبابية الخلفية';

  @override
  String get appearanceBackgroundBlurSubtitle => 'ضبط ضبابية الطبقة فوق الصورة';

  @override
  String get appearanceOverlayIntensity => 'شدة الطبقة';

  @override
  String get appearanceOverlayIntensitySubtitle =>
      'زيادة الطبقة الموحدة لجعل الواجهة أنقى';

  @override
  String get appearanceOverlayBrightness => 'سطوع الطبقة';

  @override
  String get appearanceOverlayBrightnessSubtitle =>
      'تفتيح أو تعتيم الطبقة دون تعديل الصورة نفسها';

  @override
  String get appearanceChatTextSize => 'حجم نص المحادثة';

  @override
  String get appearanceChatTextSizeSubtitle =>
      'يؤثر فقط على رسائل المستخدم وردود الذكاء الاصطناعي ولوحة التفكير';

  @override
  String get appearanceTextColorTitle => 'لون نص المحادثة';

  @override
  String get appearanceTextColorSubtitle =>
      'يتكيف افتراضياً مع الخلفية، أو يمكنك تثبيت لون مخصص';

  @override
  String get appearanceTextColorAuto => 'تلقائي';

  @override
  String get appearanceCustomColorLabel => 'لون مخصص';

  @override
  String get appearanceCustomColorHint => '#FFFFFF أو #FF112233';

  @override
  String get appearancePreviewTip =>
      'يمكنك سحب الصورة والقرص للتكبير في المعاينة أعلاه. تبقى المعاينة قريبة من التأثير الفعلي.';

  @override
  String get appearanceColorWhite => 'أبيض';

  @override
  String get appearanceColorDarkGray => 'رمادي داكن';

  @override
  String get appearanceColorLightBlue => 'أزرق فاتح';

  @override
  String get appearanceColorNavy => 'كحلي';

  @override
  String get appearanceColorTeal => 'أزرق مخضر';

  @override
  String get appearanceColorWarmYellow => 'أصفر دافئ';

  @override
  String get appearanceInvalidHttpUrl => 'أدخل رابط صورة http(s) صالحاً';

  @override
  String get appearanceInvalidHexColor => 'أدخل #RRGGBB أو #AARRGGBB';

  @override
  String get appearanceInvalidHexColorFormat => 'رمز لون غير صالح';

  @override
  String appearancePickImageFailed(Object error) {
    return 'فشل اختيار الصورة: $error';
  }

  @override
  String get appearancePickLocalImageFirst => 'اختر صورة محلية أولاً';

  @override
  String get appearanceLocalImageMissing =>
      'لم تعد الصورة المحلية موجودة. يرجى اختيارها مجدداً';

  @override
  String appearanceAutosaveFailed(Object error) {
    return 'فشل الحفظ التلقائي: $error';
  }

  @override
  String get chatToolCalling => 'جارٍ استدعاء الأداة';

  @override
  String get chatFallbackReply =>
      'لا يمكنني إنشاء رد الآن. يرجى المحاولة مرة أخرى.';

  @override
  String get chatPermissionRequired => 'يجب تفعيل الأذونات قبل تشغيل المهام';

  @override
  String chatPermissionRequiredWithNames(Object names) {
    return 'فعّل هذه الأذونات قبل تشغيل المهام: $names';
  }

  @override
  String get chatRecentTerminalOutputNotice =>
      '[يتم عرض أحدث مخرجات الطرفية فقط]\n';

  @override
  String chatUserPrefix(Object text) {
    return 'المستخدم: $text\n';
  }

  @override
  String get permissionOverlay => 'الظهور فوق التطبيقات';

  @override
  String get permissionInstalledApps => 'الوصول إلى التطبيقات المثبتة';

  @override
  String get permissionPublicStorage => 'الوصول إلى التخزين العام';

  @override
  String get browserOverlayTitle => 'متصفح الوكيل';

  @override
  String get browserOverlayClose => 'إغلاق نافذة المتصفح';

  @override
  String get browserOverlayUnsupported =>
      'عرض أداة المتصفح غير مدعوم على هذه المنصة بعد';

  @override
  String get networkErrorMessage =>
      'عذراً، حدث تعثر في الشبكة للتو. يرجى إعادة الإرسال.';

  @override
  String get rateLimitErrorMessage =>
      'Omnibot مشغول الآن. يرجى المحاولة مرة أخرى بعد لحظة.';

  @override
  String get chatHistoryArchivedTitle => 'المحادثات المؤرشفة';

  @override
  String get chatHistoryTitle => 'سجل المحادثات';

  @override
  String get chatHistoryNoArchived => 'لا توجد محادثات مؤرشفة';

  @override
  String get chatHistoryEmpty => 'لا توجد محادثات بعد';

  @override
  String get chatHistoryArchivedToast => 'تمت الأرشفة';

  @override
  String get chatHistoryUnarchivedToast => 'تمت الإزالة من الأرشيف';

  @override
  String get chatHistoryArchiveFailed => 'تعذرت أرشفة المحادثة';

  @override
  String get chatHistoryUnarchiveFailed => 'تعذرت استعادة المحادثة';

  @override
  String get chatHistoryArchiveHint => 'اسحب لليسار على المحادثة لأرشفتها';

  @override
  String get homeDrawerArchive => 'أرشفة';

  @override
  String get homeDrawerNewChat => 'محادثة جديدة';

  @override
  String get webchatNoChats => 'ابدأ محادثة جديدة';

  @override
  String get memoryCenterTitle => 'مركز الذاكرة';

  @override
  String get memoryShortTermTitle => 'الذاكرة قصيرة المدى';

  @override
  String get memoryLongTermTitle => 'الذاكرة طويلة المدى';

  @override
  String get memoryNoShortTerm => 'لا توجد ذكريات قصيرة المدى بعد';

  @override
  String get memoryNoShortTermDesc =>
      'تستقر معلومات المعالجة من المحادثات في الذاكرة قصيرة المدى ثم تُنظَّم لاحقاً في الذاكرة طويلة المدى.';

  @override
  String get memoryFilteredNoShortTerm =>
      'لا توجد ذكريات قصيرة المدى ضمن عامل التصفية الحالي';

  @override
  String get memoryFilteredNoShortTermDesc =>
      'عد لاحقاً، ستظهر ذكريات قصيرة المدى جديدة تدريجياً.';

  @override
  String get memoryNoLongTerm => 'لم تتم تهيئة الذاكرة طويلة المدى بعد';

  @override
  String get memoryNoLongTermDesc =>
      'بمجرد تفعيل ميزة الذاكرة، ستتراكم ذكرياتك طويلة المدى عبر الجلسات هنا.';

  @override
  String get memoryDeleteConfirmTitle => 'هل أنت متأكد من الحذف؟';

  @override
  String get memoryDeleteWarning => 'لا يمكن التراجع عن هذا الإجراء';

  @override
  String get memoryEditDisabled => 'تعديل الذاكرة قصيرة المدى غير مدعوم';

  @override
  String get memoryDeleteDisabled => 'حذف الذاكرة قصيرة المدى غير مدعوم';

  @override
  String get memoryGreeting => 'مرحباً،\nسنحتفظ بذكرياتك معاً هنا.';

  @override
  String memorySelectedCount(Object n) {
    return 'تم تحديد $n';
  }

  @override
  String get memoryDeselectAll => 'إلغاء تحديد الكل';

  @override
  String get memoryEditTitle => 'تعديل الذاكرة';

  @override
  String get memoryIdLabel => 'معرّف الذاكرة';

  @override
  String get memoryMatchScore => 'درجة التطابق';

  @override
  String get memoryAdditionalInfo => 'معلومات إضافية';

  @override
  String get memoryAddLongTerm => 'إضافة ذاكرة طويلة المدى';

  @override
  String get memorySaveToLongTerm => 'حفظ في الذاكرة طويلة المدى';

  @override
  String get memoryLongTermAdded => 'تمت إضافة الذاكرة طويلة المدى';

  @override
  String get memoryEditLongTerm => 'تعديل الذاكرة طويلة المدى';

  @override
  String get memorySaveChanges => 'حفظ التغييرات';

  @override
  String get memoryDeleteLongTermConfirm => 'حذف هذه الذاكرة طويلة المدى؟';

  @override
  String get memoryLongTermDeleted => 'تم حذف الذاكرة طويلة المدى';

  @override
  String memoryLongTermFailed(Object error) {
    return 'فشلت عملية الذاكرة طويلة المدى: $error';
  }

  @override
  String get memoryNoMemories => 'لا توجد ذكريات';

  @override
  String get memoryNoMemoriesDesc => 'ابدأ بالاستكشاف وأضف المحتوى الذي يعجبك';

  @override
  String get pluginMarketTitle => 'متجر الإضافات';

  @override
  String get pluginMarketEmpty => 'لا توجد إضافات متاحة';

  @override
  String get pluginMarketEmptyDesc =>
      'ستظهر الإضافات الرسمية هنا بمجرد الاتصال';

  @override
  String get pluginInstall => 'تثبيت';

  @override
  String get pluginUpdate => 'تحديث';

  @override
  String get pluginUninstall => 'إلغاء التثبيت';

  @override
  String get pluginCancel => 'إلغاء';

  @override
  String get pluginNoDescription => 'لا يوجد وصف';

  @override
  String get pluginIncompatible => 'هذه الإضافة غير متوافقة مع الإصدار الحالي';

  @override
  String get pluginLoadFailed => 'فشل تحميل متجر الإضافات';

  @override
  String get pluginInstallFailed => 'فشل تثبيت الإضافة';

  @override
  String get pluginUpdateFailed => 'فشل تحديث الإضافة';

  @override
  String get pluginToggleFailed => 'فشل تبديل حالة الإضافة';

  @override
  String get pluginUninstallFailed => 'فشل إلغاء تثبيت الإضافة';

  @override
  String get pluginUninstallTitle => 'إلغاء تثبيت الإضافة';

  @override
  String pluginUninstallConfirmMsg(Object name) {
    return 'إلغاء تثبيت \"$name\"؟';
  }

  @override
  String pluginInstalledMsg(Object name) {
    return 'تم تثبيت $name';
  }

  @override
  String pluginUpdatedMsg(Object name) {
    return 'تم تحديث $name';
  }

  @override
  String pluginEnabledMsg(Object name) {
    return 'تم تفعيل $name';
  }

  @override
  String pluginDisabledMsg(Object name) {
    return 'تم تعطيل $name';
  }

  @override
  String pluginUninstalledMsg(Object name) {
    return 'تم إلغاء تثبيت $name';
  }

  @override
  String get pluginKindBundledModule => 'وحدة مدمجة';

  @override
  String get pluginKindRuntimeBundle => 'حزمة تشغيل';

  @override
  String get pluginKindCompanionApp => 'تطبيق مرافق';

  @override
  String get pluginDetailTitle => 'تفاصيل الإضافة';

  @override
  String get pluginSearchHint => 'ابحث في الإضافات أو الأوصاف أو القدرات';

  @override
  String get pluginSearchEmpty => 'لا توجد إضافات مطابقة';

  @override
  String get pluginAboutTitle => 'حول';

  @override
  String get pluginCapabilitiesTitle => 'القدرات';

  @override
  String get pluginNoCapabilities => 'لا تعلن هذه الإضافة عن قدرات إضافية';

  @override
  String get pluginInformationTitle => 'المعلومات';

  @override
  String get pluginPublisherLabel => 'المطور';

  @override
  String get pluginVersionLabel => 'الإصدار';

  @override
  String get pluginTypeLabel => 'النوع';

  @override
  String get pluginDownloadSizeLabel => 'حجم التنزيل';

  @override
  String get pluginInterfaceVersionLabel => 'إصدار الواجهة';

  @override
  String get pluginStatusInstalled => 'مثبتة';

  @override
  String get pluginStatusEnabled => 'مفعلة';

  @override
  String get pluginStatusNotInstalled => 'غير مثبتة';

  @override
  String get pluginEnableTitle => 'تفعيل الإضافة';

  @override
  String get pluginEnableDescription =>
      'السماح للوكيل باستخدام قدرات هذه الإضافة';

  @override
  String get pluginRetry => 'إعادة المحاولة';

  @override
  String get skillStoreTitle => 'متجر المهارات';

  @override
  String get skillBuiltin => 'مدمجة';

  @override
  String get skillOfficial => 'رسمية';

  @override
  String get skillUser => 'المستخدم';

  @override
  String get skillInstalled => 'مثبتة';

  @override
  String get skillNotInstalled => 'غير مثبتة';

  @override
  String get skillEnabled => 'مفعلة';

  @override
  String get skillDisabled => 'معطلة';

  @override
  String get skillInstall => 'تثبيت';

  @override
  String get skillDelete => 'حذف';

  @override
  String get skillEmpty => 'لا توجد مهارات متاحة';

  @override
  String get skillNoDescription => 'لا يوجد وصف';

  @override
  String get skillBuiltinRemovedDesc =>
      'تمت إزالة هذه المهارة المدمجة من مساحة العمل. يمكنك إعادة تثبيتها في أي وقت.';

  @override
  String get skillDeleteTitle => 'حذف المهارة';

  @override
  String skillDeleteConfirmMsg(Object name) {
    return 'حذف \"$name\"؟';
  }

  @override
  String get skillDeleted => 'تم الحذف';

  @override
  String get skillDeleteFailed => 'فشل الحذف';

  @override
  String skillInstalledMsg(Object name) {
    return 'تم تثبيت $name';
  }

  @override
  String get skillInstallFailed => 'فشل التثبيت';

  @override
  String skillEnabledMsg(Object name) {
    return 'تم تفعيل $name';
  }

  @override
  String skillDisabledMsg(Object name) {
    return 'تم تعطيل $name';
  }

  @override
  String get skillToggleFailed => 'فشل التبديل';

  @override
  String get skillSyncOfficialTooltip => 'تثبيت/تحديث المهارات الرسمية';

  @override
  String skillSyncOfficialSuccess(Object count) {
    return 'تمت مزامنة المهارات الرسمية ($count)';
  }

  @override
  String get skillSyncOfficialFailed => 'فشلت مزامنة المهارات الرسمية';

  @override
  String get skillLoadFailed => 'فشل تحميل المهارات';

  @override
  String get modelProviderConfigTitle => 'إعداد المزود';

  @override
  String get modelProviderConfigDesc =>
      'إضافة وتبديل وصيانة أسماء مزودي خدمة النماذج وعناوينها ومفاتيحها.';

  @override
  String get modelProviderName => 'اسم المزود';

  @override
  String get modelProviderNameHint => 'مثال: DeepSeek';

  @override
  String get modelProviderBaseUrlHint =>
      'أضف # في النهاية لتعطيل الإكمال التلقائي لمسار الطلب';

  @override
  String get modelProviderApiKeyHint =>
      'ستُرسل الطلبات دون مصادقة عند ترك مفتاح API فارغاً.';

  @override
  String get modelListTitle => 'قائمة النماذج';

  @override
  String get modelListDesc =>
      'يدعم إضافة النماذج يدوياً أو جلب قائمة النماذج البعيدة من المزود الحالي.';

  @override
  String modelListCount(Object count) {
    return 'إجمالي $count نموذجاً';
  }

  @override
  String get modelAddPrompt => 'يرجى إضافة نموذج!';

  @override
  String get modelBuiltinProvider => 'مزود مدمج';

  @override
  String get modelIdEmpty =>
      'لا يمكن أن يكون معرّف النموذج فارغاً ولا أن يبدأ بـ \'scene.\'';

  @override
  String get modelAlreadyExists => 'النموذج موجود بالفعل';

  @override
  String get modelAdded => 'تمت إضافة النموذج';

  @override
  String get modelDeleted => 'تم حذف النموذج';

  @override
  String get modelDeleteFailed => 'فشل حذف النموذج';

  @override
  String get modelIdHint => 'أدخل معرّف النموذج';

  @override
  String get modelAddProviderTitle => 'إضافة مزود';

  @override
  String get modelAddButton => 'إضافة';

  @override
  String get modelProviderAdded => 'تمت إضافة المزود';

  @override
  String modelProviderAddFailed(Object error) {
    return 'فشلت إضافة المزود: $error';
  }

  @override
  String get modelDeleteProviderTitle => 'حذف المزود';

  @override
  String modelDeleteProviderMsg(Object name) {
    return 'حذف \"$name\"؟ سيتم الاحتفاظ بارتباطات المشاهد، ولكنك ستحتاج إلى إعادة اختيار مزود متاح.';
  }

  @override
  String get modelProviderDeleted => 'تم حذف المزود';

  @override
  String modelProviderDeleteFailed(Object error) {
    return 'فشل حذف المزود: $error';
  }

  @override
  String get modelProviderLoadFailed => 'فشل تحميل إعدادات مزود النماذج';

  @override
  String modelProviderSwitchFailed(Object error) {
    return 'فشل تبديل المزودين: $error';
  }

  @override
  String get modelProviderBaseUrlRequired => 'أدخل رابط Base URL أولاً';

  @override
  String get modelProviderInvalidBaseUrl =>
      'أدخل رابط Base URL بصيغة http(s) صالحة';

  @override
  String get modelProviderAdvancedSummary =>
      'عنوان الطلب والترويسات المخصصة وخيارات الطلب';

  @override
  String get modelProviderRequestOptions => 'خيارات الطلب';

  @override
  String get modelProviderRequestOptionDefault =>
      'اتركه فارغاً لاستخدام القيمة الافتراضية';

  @override
  String get modelProviderRequestOptionsFixHint =>
      'افتح الإعدادات المتقدمة وصحّح القيمة ثم احفظ.';

  @override
  String get modelProviderExtraBodyLabel => 'حقول إضافية للطلب (JSON)';

  @override
  String get modelProviderExtraBodyHelper =>
      'تُضاف إلى كل طلب يُرسل إلى هذا المزود، وتُخزَّن مشفّرة.';

  @override
  String get modelProviderExtraBodyUnreadable =>
      'تعذّر تحميل الحقول المحفوظة. اتركه فارغاً للإبقاء عليها.';

  @override
  String get modelProviderExtraBodyInvalid =>
      'يجب أن تكون الحقول الإضافية كائن JSON صالحاً';

  @override
  String modelProviderExtraBodyReserved(Object keys) {
    return 'لا يمكن تعيين هذه الحقول هنا: $keys';
  }

  @override
  String get modelProviderTimeoutLabel => 'المهلة (بالثواني)';

  @override
  String get modelProviderTimeoutInvalid =>
      'يجب أن تكون المهلة عدداً صحيحاً من 1 إلى 3600';

  @override
  String get modelProviderMaxRetriesLabel => 'الحد الأقصى لإعادة المحاولة';

  @override
  String get modelProviderMaxRetriesInvalid =>
      'يجب أن يكون الحد الأقصى لإعادة المحاولة عدداً صحيحاً من 0 إلى 5';

  @override
  String modelProviderFetchedModels(Object count) {
    return 'تم جلب $count نموذجاً';
  }

  @override
  String modelProviderFetchingElapsed(int seconds) {
    return 'جارٍ جلب النماذج… $seconds ث';
  }

  @override
  String get modelProviderFetchOutdated => 'تغيّر الاتصال أثناء الجلب';

  @override
  String get modelProviderFetchAgain => 'إعادة الجلب';

  @override
  String get modelProviderListHelp => 'يعرض ما يرسله المزوّد لهذا المفتاح.';

  @override
  String modelProviderEnableManyTitle(int count) {
    return 'تفعيل $count نموذج؟';
  }

  @override
  String get modelProviderEnableManyMessage =>
      'ستكون متاحة في المشاهد والدردشة.';

  @override
  String get modelProviderEnableManyConfirm => 'تفعيل';

  @override
  String modelProviderFetchFailed(Object error) {
    return 'فشل جلب قائمة النماذج: $error';
  }

  @override
  String get sceneModelMapping => 'ربط المشاهد';

  @override
  String get sceneModelMappingDesc =>
      'اربط المزودين والنماذج حسب المشهد. ستستمر المشاهد غير المرتبطة في استخدام النموذج الافتراضي.';

  @override
  String get sceneModelRefreshList => 'تحديث قائمة النماذج';

  @override
  String get sceneModelSearchHint =>
      'انقر على الزر الموجود على اليمين للبحث والطي واختيار النماذج حسب المزود؛ يظل شريط البحث العلوي ثابتاً.';

  @override
  String get sceneModelNoScenes => 'لا توجد مشاهد قابلة للإعداد';

  @override
  String get sceneModelLoadFailed => 'فشل تحميل إعدادات نماذج المشاهد';

  @override
  String sceneModelPartialUpdateFailed(Object profiles) {
    return 'تم تحديث بعض النماذج، لكن المزودين التاليين فشلوا: $profiles';
  }

  @override
  String sceneModelUpdatedModels(Object count) {
    return 'تم تحديث $count نموذجاً';
  }

  @override
  String sceneModelRefreshFailed(Object error) {
    return 'فشل تحديث قائمة النماذج: $error';
  }

  @override
  String get sceneModelInvalidModelId =>
      'لا يمكن أن يبدأ معرّف النموذج بـ scene.';

  @override
  String sceneModelBoundToast(Object scene, Object model) {
    return '$scene يستخدم الآن $model';
  }

  @override
  String sceneModelSaveFailed(Object scene, Object error) {
    return 'فشل حفظ $scene: $error';
  }

  @override
  String sceneModelBindingCleared(Object scene) {
    return 'تم مسح الربط للمشهد $scene';
  }

  @override
  String sceneModelDefaultRestored(Object scene) {
    return 'عاد $scene إلى النموذج الافتراضي';
  }

  @override
  String sceneModelClearFailed(Object scene, Object error) {
    return 'فشل مسح $scene: $error';
  }

  @override
  String get modelsNoAvailableModels => 'لا توجد نماذج متاحة';

  @override
  String get alarmSaved => 'تم حفظ إعدادات المنبه';

  @override
  String get alarmRingtoneSource => 'مصدر النغمة';

  @override
  String get alarmSystemDefault => 'افتراضي النظام';

  @override
  String get alarmSystemDefaultDesc => 'لا يتطلب إعداداً إضافياً، أفضل توافق';

  @override
  String get alarmLocalMp3 => 'ملف MP3 محلي';

  @override
  String get alarmLocalMp3Desc => 'اختر ملف MP3 من هاتفك كنغمة للمنبه';

  @override
  String get alarmMp3Url => 'رابط MP3';

  @override
  String get alarmMp3UrlDesc =>
      'استخدم رابط HTTP(S) لتشغيل ملف MP3 عبر الإنترنت';

  @override
  String get alarmAudioPermissionDenied => 'لم يُمنح إذن قراءة الصوت';

  @override
  String get alarmInvalidFilePath =>
      'مسار الملف غير صالح، يرجى الاختيار مجدداً';

  @override
  String get alarmSelectLocalFirst => 'يرجى اختيار ملف MP3 محلي أولاً';

  @override
  String get alarmEnterHttpsUrl => 'يرجى إدخال رابط MP3 بصيغة HTTP(S)';

  @override
  String get alarmLocalFile => 'ملف محلي';

  @override
  String get alarmSelectMp3 => 'اختر ملف MP3';

  @override
  String get authorizePageTitle => 'تصريح أذونات التطبيق';

  @override
  String get authorizeReceiveNotifications => 'استلام إشعارات الرسائل';

  @override
  String get authorizeNotificationsDesc =>
      'فعّل هذا الخيار للحصول على تحديثات تقدم المهام في الوقت المناسب';

  @override
  String get storageUsageTitle => 'استخدام التخزين';

  @override
  String get storageUsageSubtitle =>
      'عرض تفاصيل استخدام التخزين والتنظيف حسب الفئة';

  @override
  String get storageAnalyzeFailed => 'فشل تحليل التخزين، يرجى المحاولة مجدداً';

  @override
  String storageCategoryCleaned(Object name, Object size) {
    return 'تم تنظيف $name وتحرير $size';
  }

  @override
  String get storageCleanFailed => 'فشل التنظيف، يرجى المحاولة لاحقاً';

  @override
  String storageCleanCategory(Object name) {
    return 'تنظيف $name';
  }

  @override
  String get storageCleanConfirmMsg => 'هل تؤكد تنظيف هذه الفئة؟';

  @override
  String get storageCleanScope => 'نطاق التنظيف';

  @override
  String get storageCleanAll => 'الكل';

  @override
  String get storageClean7Days => 'قبل 7 أيام';

  @override
  String get storageClean30Days => 'قبل 30 يوماً';

  @override
  String storageStrategyName(Object name) {
    return 'الاستراتيجية: $name';
  }

  @override
  String storageStrategyDone(Object size) {
    return 'اكتملت الاستراتيجية، تم تحرير $size';
  }

  @override
  String storageStrategyPartialDone(Object count, Object size) {
    return 'اكتملت الاستراتيجية، تم تحرير $size، لم تنجح $count عناصر بالكامل';
  }

  @override
  String get storageStrategyFailed => 'فشلت الاستراتيجية، يرجى المحاولة لاحقاً';

  @override
  String get storageLoadFailed => 'فشل التحميل';

  @override
  String get storageReanalyze => 'إعادة التحليل';

  @override
  String get storageTotalUsage => 'إجمالي الاستخدام';

  @override
  String get storageAppSize => 'حجم التطبيق';

  @override
  String get storageUserData => 'بيانات المستخدم';

  @override
  String get storageCleanable => 'قابل للتنظيف';

  @override
  String storageStatsSource(Object source) {
    return 'مصدر الإحصائيات: $source';
  }

  @override
  String storagePackageName(Object name) {
    return 'الحزمة الحالية: $name';
  }

  @override
  String get storageTrendFirst =>
      'هذا هو التحليل الأول. ستظهر اتجاهات الاستخدام في التحليلات القادمة.';

  @override
  String get storageSmartCleanup => 'تنظيف ذكي';

  @override
  String get storageExecute => 'تنفيذ';

  @override
  String get storageUsageAnalysis => 'تحليل الاستخدام';

  @override
  String get storageClean => 'تنظيف';

  @override
  String get storageRiskLow => 'مخاطرة منخفضة';

  @override
  String get storageRiskCaution => 'حذر';

  @override
  String get storageRiskHigh => 'مخاطرة عالية';

  @override
  String get storageReadOnly => 'للقراءة فقط';

  @override
  String get storageSystemStats => 'إحصائيات النظام (أقرب لإعدادات النظام)';

  @override
  String get storageDirectoryScan => 'تقدير مسح المجلدات';

  @override
  String get storageAdditionalInfo => 'معلومات إضافية';

  @override
  String get storageCatAppBinary => 'ملفات التطبيق التنفيذية';

  @override
  String get storageCatAppBinaryDesc => 'ملفات التطبيق المثبتة (APK/AAB split)';

  @override
  String get storageCatCache => 'ذاكرة التخزين المؤقت';

  @override
  String get storageCatCacheDesc => 'ملفات مؤقتة وذاكرة صور، آمنة للتنظيف';

  @override
  String get storageCatCacheHint =>
      'ستُعاد إنشاؤها تلقائياً أثناء الاستخدام بعد التنظيف';

  @override
  String get storageCatConversation => 'سجل المحادثات';

  @override
  String get storageCatConversationDesc =>
      'سجل الدردشة وتنفيذ الأدوات (تقديري)';

  @override
  String get storageCatConversationHint =>
      'سيحذف سجلات الرسائل التاريخية ولا يمكن استعادتها';

  @override
  String get storageCatDatabaseOther => 'قواعد بيانات أخرى';

  @override
  String get storageCatDatabaseOtherDesc => 'الفهارس وجداول النظام';

  @override
  String get storageCatWorkspaceBrowser => 'مخلفات متصفح مساحة العمل';

  @override
  String get storageCatWorkspaceBrowserDesc =>
      'لقطات المتصفح والتنزيلات والملفات الوسيطة';

  @override
  String get storageCatWorkspaceBrowserHint =>
      'سيحذف الملفات الوسيطة لأداة المتصفح';

  @override
  String get storageCatWorkspaceOffloads => 'ملفات مساحة العمل المؤجلة';

  @override
  String get storageCatWorkspaceOffloadsDesc =>
      'مخرجات الأدوات غير المتصلة والملفات المؤقتة';

  @override
  String get storageCatWorkspaceOffloadsHint =>
      'يحذف المخرجات المحفوظة محلياً فقط ولا يؤثر على الوظائف الأساسية';

  @override
  String get storageCatWorkspaceAttachments => 'مرفقات مساحة العمل';

  @override
  String get storageCatWorkspaceAttachmentsDesc =>
      'ملفات المرفقات المستخدمة في المهام السابقة';

  @override
  String get storageCatWorkspaceAttachmentsHint =>
      'قد يؤثر على عرض المرفقات في المهام السابقة';

  @override
  String get storageCatWorkspaceShared => 'مشاركات مساحة العمل';

  @override
  String get storageCatWorkspaceSharedDesc =>
      'ملفات مساحة العمل المشتركة عبر المهام';

  @override
  String get storageCatWorkspaceSharedHint =>
      'قد يؤثر على المهام اللاحقة التي تعيد استخدام الملفات المشتركة';

  @override
  String get storageCatWorkspaceMemory => 'بيانات ذاكرة مساحة العمل';

  @override
  String get storageCatWorkspaceMemoryDesc =>
      'الذاكرة طويلة/قصيرة المدى وبيانات الفهرس';

  @override
  String get storageCatWorkspaceUserFiles => 'ملفات المستخدم في مساحة العمل';

  @override
  String get storageCatWorkspaceUserFilesDesc =>
      'الملفات التي حفظها المستخدم يدوياً في مساحة العمل';

  @override
  String get storageCatTerminalLocal => 'بيئة تشغيل الطرفية (محلي)';

  @override
  String get storageCatTerminalLocalDesc =>
      'مجلد التشغيل المحلي لطرفية Alpine/Ubuntu';

  @override
  String get storageCatTerminalLocalHint =>
      'سيحذف المجلد المحلي للطرفية وسيتطلب إعادة التهيئة';

  @override
  String get storageCatTerminalBootstrap => 'بيئة تشغيل الطرفية (التمهيد)';

  @override
  String get storageCatTerminalBootstrapDesc =>
      'ملفات التمهيد proot/lib/rootfs';

  @override
  String get storageCatTerminalBootstrapHint =>
      'سيحذف ملفات تمهيد الطرفية وسيتطلب إعادة التهيئة';

  @override
  String get storageCatSharedDrafts => 'المسودات المشتركة';

  @override
  String get storageCatSharedDraftsDesc =>
      'ذاكرة مسودات الاستيراد من المشاركة الخارجية';

  @override
  String get storageCatSharedDraftsHint => 'سيحذف مرفقات المسودات غير المرسلة';

  @override
  String get storageCatMcpInbox => 'صندوق وارد MCP';

  @override
  String get storageCatMcpInboxDesc => 'مجلد استقبال نقل ملفات MCP';

  @override
  String get storageCatMcpInboxHint =>
      'سيحذف الملفات الموجودة في صندوق وارد MCP';

  @override
  String get storageCatLegacyWorkspace => 'بيانات قديمة';

  @override
  String get storageCatLegacyWorkspaceDesc =>
      'مجلدات مساحة العمل القديمة المتبقية بعد الترقية';

  @override
  String get storageCatLegacyWorkspaceHint =>
      'تأكد من عدم الحاجة إليها قبل التنظيف';

  @override
  String get storageCatOtherUserData => 'بيانات أخرى';

  @override
  String get storageCatOtherUserDataDesc => 'بيانات لا تطابق أي قاعدة فئة';

  @override
  String get storageStrategySafeQuick => 'تنظيف سريع وآمن';

  @override
  String get storageStrategySafeQuickDesc =>
      'إعطاء الأولوية لتنظيف الذاكرة المؤقتة منخفضة المخاطرة والملفات المؤقتة';

  @override
  String get storageStrategyBalanceDeep => 'تنظيف عميق متوازن';

  @override
  String get storageStrategyBalanceDeepDesc =>
      'تحرير مساحة أكبر مع الحفاظ على بيانات وملفات المستخدم الأساسية';

  @override
  String get storageStrategyFree1gb => 'هدف تحرير 1GB';

  @override
  String get storageStrategyFree1gbDesc =>
      'التنظيف بترتيب الأعلى قيمة لتحقيق هدف تحرير 1GB';

  @override
  String get storageHintConversation =>
      'إذا لم تتحرر المساحة، أعد دخول الصفحة وشغّل \"إعادة التحليل\"';

  @override
  String get storageHintTerminal =>
      'بعد تنظيف بيئة الطرفية، يمكنك إعادة تهيئتها من صفحة بيئة الطرفية';

  @override
  String get storageHintGeneral =>
      'إذا فشل التنظيف، حاول مرة أخرى لاحقاً أو أعد تشغيل التطبيق';

  @override
  String get storageHintNotCleanable => 'هذه الفئة غير قابلة للتنظيف حالياً';

  @override
  String get storageHintSkipped => 'تم تخطي هذه الفئة (اختيارية)';

  @override
  String storageCleanPartialFailed(Object hint) {
    return 'فشل تنظيف بعض العناصر: $hint';
  }

  @override
  String get storageCleanPartialFailedGeneric =>
      'فشل تنظيف بعض الملفات، يرجى المحاولة لاحقاً';

  @override
  String storageTrendVsLast(Object cleanable, Object total) {
    return 'مقارنة بآخر تحليل: الإجمالي $total، القابل للتنظيف $cleanable';
  }

  @override
  String storageLastAnalyzed(Object time) {
    return 'آخر تحليل: $time';
  }

  @override
  String get aboutDescription =>
      'Omnibot هو تطبيق مساعد ذكاء اصطناعي يرتكز على\nالمحادثة الذكية، باستخدام الفهم الدلالي\nوالتعلم المستمر للمساعدة في معالجة المعلومات\nودعم القرار والإدارة اليومية.';

  @override
  String get aboutBetaProgramTitle => 'الانضمام للاختبار التجريبي';

  @override
  String get aboutBetaProgramDescription =>
      'احصل على تحديثات بيتا الرباعية بشكل أسرع.';

  @override
  String get aboutBetaProgramToggleFailed =>
      'فشل تحديث تفضيل الاختبار التجريبي';

  @override
  String get aboutPreferencesSectionTitle => 'التحديث والاختبار';

  @override
  String get aboutApkSourceTitle => 'مصدر تنزيل APK';

  @override
  String get aboutApkSourceDescription =>
      'اختر مصدر تنزيل تحديثات التطبيق وواجهة الويب للخدمة المحلية.';

  @override
  String get aboutApkSourceDisclaimer =>
      'باستخدامك هذا التطبيق، فإنك توافق على سياسة الخصوصية الخاصة بنا وتوافق على جمع معلومات استخدام مجهولة المصدر عبر خادم الموقع مفتوح المصدر للمساعدة في تحسين البرنامج. تتحمل وحدك مسؤولية أي خسارة أو عواقب تنشأ عن استخدامك للتطبيق.';

  @override
  String get aboutApkSourceOptionCnb => 'موقع Omnibot';

  @override
  String get aboutApkSourceOptionCnbDescription => 'مُستضاف عبر موقع Omnibot';

  @override
  String get aboutApkSourceOptionGithub => 'GitHub';

  @override
  String get aboutApkSourceOptionGithubDescription => 'مصدر الإصدارات الرسمي';

  @override
  String get aboutApkSourceSwitchFailed => 'فشل تبديل مصدر تنزيل APK';

  @override
  String get aboutUpdateHintDefault =>
      'تحقق من التحديثات للحصول على أحدث إصدار';

  @override
  String get workspaceMemoryLoadFailed => 'فشل تحميل إعداد ذاكرة مساحة العمل';

  @override
  String get agentSoulSaved => 'تم حفظ إعداد روح الوكيل';

  @override
  String get agentSoulSaveFailed => 'فشل حفظ إعداد روح الوكيل';

  @override
  String get chatPromptSaved => 'تم حفظ موجه النظام الخاص بالمحادثة فقط';

  @override
  String get chatPromptSaveFailed => 'فشل حفظ موجه النظام الخاص بالمحادثة فقط';

  @override
  String get workspaceMemorySaved => 'تم حفظ MEMORY.md';

  @override
  String get workspaceMemorySaveFailed => 'فشل حفظ MEMORY.md';

  @override
  String get workspaceEmbeddingToggleFailed =>
      'فشل تحديث مفتاح التضمين الدلالي للذاكرة';

  @override
  String get workspaceRollupToggleFailed => 'فشل تحديث مفتاح التلخيص الليلي';

  @override
  String get workspaceRollupDone => 'اكتمل التلخيص';

  @override
  String get workspaceRollupFailed => 'فشل التلخيص';

  @override
  String get workspaceNone => 'لا يوجد';

  @override
  String get workspaceMemoryTitle => 'ذاكرة مساحة العمل';

  @override
  String get workspaceMemoryCapability => 'قدرة الذاكرة';

  @override
  String get workspaceEmbeddingReady => 'تم الإعداد، البحث بالمتجهات متاح';

  @override
  String get workspaceEmbeddingNotReady => 'غير مُعد، سيعود للبحث المعجمي';

  @override
  String get workspaceGoToConfig =>
      'انتقل إلى إعداد نماذج المشاهد لإعداد نموذج التضمين';

  @override
  String get workspaceNightlyRollup => 'تلخيص الذاكرة الليلي (22:00)';

  @override
  String workspaceLastRun(Object time) {
    return 'آخر تشغيل: $time';
  }

  @override
  String workspaceNextRun(Object time) {
    return 'التشغيل التالي: $time';
  }

  @override
  String get workspaceRollupNow => 'لخّص الآن';

  @override
  String get workspaceSettingsAndMemory => 'إعدادات الوكيل والذاكرة';

  @override
  String get agentSoulSetting => 'روح الوكيل';

  @override
  String get chatPromptSetting => 'موجه النظام للمحادثة فقط';

  @override
  String get workspaceMemoryMd => 'MEMORY.md (الذاكرة طويلة المدى)';

  @override
  String get personalizationTitle => 'الشخصية والتعليمات';

  @override
  String get personalizationSubtitle => 'اختر كيف يجيبك الوكلاء';

  @override
  String get personalizationAppliesNote =>
      'يسري بدءاً من رسالتك التالية، في الجلسات الجديدة والحالية.';

  @override
  String get personalizationLoadFailed => 'فشل تحميل إعدادات الشخصية';

  @override
  String get personalizationRetry => 'إعادة المحاولة';

  @override
  String get personalizationSave => 'حفظ';

  @override
  String get personalizationSaved => 'تم حفظ إعدادات الشخصية';

  @override
  String get personalizationSaveFailed =>
      'لم يتم الحفظ. تغييراتك ما زالت هنا؛ حاول مرة أخرى.';

  @override
  String get personalizationGlobalSection => 'جميع الوكلاء';

  @override
  String get personalizationPreset => 'شخصية جاهزة';

  @override
  String get personalizationPresetBalanced => 'متوازن';

  @override
  String get personalizationPresetConcise => 'موجز';

  @override
  String get personalizationPresetFriendly => 'ودود';

  @override
  String get personalizationPresetCriticalReviewer => 'مراجع ناقد';

  @override
  String get personalizationPresetTeacher => 'معلم';

  @override
  String get personalizationPersonality => 'وصفك الخاص';

  @override
  String get personalizationPersonalityHint =>
      'مثال: فضولي، هادئ، بحس فكاهة جاف';

  @override
  String get personalizationTone => 'النبرة';

  @override
  String get personalizationToneNeutral => 'محايدة';

  @override
  String get personalizationToneWarm => 'دافئة';

  @override
  String get personalizationToneDirect => 'مباشرة';

  @override
  String get personalizationToneFormal => 'رسمية';

  @override
  String get personalizationLength => 'طول الإجابة';

  @override
  String get personalizationLengthShort => 'قصيرة';

  @override
  String get personalizationLengthMedium => 'متوسطة';

  @override
  String get personalizationLengthDetailed => 'مفصلة';

  @override
  String get personalizationLanguage => 'لغة الإجابة';

  @override
  String get personalizationLanguageHint => 'مثال: العربية';

  @override
  String get personalizationInstructions => 'تعليمات مخصصة';

  @override
  String get personalizationInstructionsHint =>
      'ما الذي يجب أن يعرفه الوكلاء أو يفعلوه دائماً؟';

  @override
  String get personalizationNotSet => 'غير محدد';

  @override
  String get personalizationUseGlobal => 'مثل جميع الوكلاء';

  @override
  String get personalizationOverridesSection => 'لكل وكيل';

  @override
  String get personalizationOverridesNote =>
      'الحقول الفارغة تستخدم إعدادات جميع الوكلاء.';

  @override
  String get personalizationOverrideActive => 'له إعداداته الخاصة';

  @override
  String get personalizationOverrideClear => 'مسح الإعدادات الخاصة';

  @override
  String personalizationOverrideLimit(Object count) {
    return 'يمكن أن يكون لـ $count وكيلاً كحد أقصى إعدادات خاصة.';
  }

  @override
  String get personalizationAgentsLoadFailed => 'تعذر تحميل قائمة الوكلاء.';

  @override
  String get personalizationTooLong => 'النص طويل جداً. اختصره للحفظ.';

  @override
  String get personalizationUnsavedTitle => 'تجاهل التغييرات؟';

  @override
  String get personalizationUnsavedBody => 'لم يتم حفظ تغييراتك.';

  @override
  String get personalizationKeepEditing => 'متابعة التحرير';

  @override
  String get personalizationDiscard => 'تجاهل';

  @override
  String get alpineNodeJs => 'بيئة تشغيل Node.js';

  @override
  String get alpineNpm => 'مدير حزم Node.js';

  @override
  String get alpineGit => 'التحكم بالإصدارات Git';

  @override
  String get alpinePython => 'مفسر Python';

  @override
  String get alpinePip => 'مشاريع وحزم Python';

  @override
  String get alpinePipInstall => 'مثبت حزم Python';

  @override
  String get alpineCodex => 'OpenAI Codex CLI لوكلاء ACP';

  @override
  String get alpineClaudeCode => 'Anthropic Claude Code CLI لوكلاء ACP';

  @override
  String get alpineOpenCode => 'OpenCode CLI مع دعم ACP المدمج';

  @override
  String get alpineKimiCode => 'Kimi Code CLI الرسمي وواجهة الويب المحلية';

  @override
  String get alpinePi => 'Pi Agent مع دعم أدوات MCP';

  @override
  String get alpineSshClient => 'عميل SSH';

  @override
  String get alpineSshpass => 'مساعد كلمة مرور SSH';

  @override
  String get alpineOpenSshServer => 'خادم OpenSSH';

  @override
  String get alpineDetectFailed => 'فشل فحص بيئة الطرفية';

  @override
  String get alpineBootTasksLoadFailed => 'تعذر تحميل الخدمات';

  @override
  String get alpineConfigOpenFailed => 'فشل فتح إعدادات بيئة الطرفية';

  @override
  String get alpineBootTaskAdded => 'تمت إضافة الخدمة';

  @override
  String get alpineBootTaskUpdated => 'تم تحديث الخدمة';

  @override
  String get alpineBootTaskSaveFailed => 'تعذر حفظ الخدمة';

  @override
  String get alpineBootEnabled => 'تم تفعيل التشغيل التلقائي عند فتح التطبيق';

  @override
  String get alpineBootDisabled => 'تم تعطيل التشغيل التلقائي';

  @override
  String get alpineBootTaskUpdateFailed => 'تعذر تحديث الخدمة';

  @override
  String get alpineDeleteBootTask => 'حذف الخدمة';

  @override
  String alpineDeleteBootTaskMsg(Object name) {
    return 'حذف \"$name\"؟';
  }

  @override
  String get alpineBootTaskDeleted => 'تم حذف الخدمة';

  @override
  String get alpineBootTaskDeleteFailed => 'تعذر حذف الخدمة';

  @override
  String get alpineCommandSent => 'تم إرسال أمر البدء';

  @override
  String get alpineStartFailed => 'تعذر بدء الخدمة';

  @override
  String get alpineDetecting => 'جارٍ فحص البيئة';

  @override
  String alpineStartConfig(Object count) {
    return 'بدء الإعداد ($count عناصر)';
  }

  @override
  String get alpineAllReady => 'الكل جاهز';

  @override
  String get alpineDetectingDesc =>
      'فحص معلومات إصدارات أدوات التطوير الشائعة في نظام الطرفية المحدد.';

  @override
  String alpineReadyCount(Object ready, Object total) {
    return '$ready/$total عناصر جاهزة في نظام الطرفية المحدد. تحقق من العناصر المفقودة وقم بإعدادها تلقائياً في ReTerminal.';
  }

  @override
  String get alpineBootTasks => 'الخدمات';

  @override
  String get alpineBootTasksDesc =>
      'أوامر تستمر في العمل داخل الطرفية. تبدأ الخدمات المفعلة عند فتح Omnibot.';

  @override
  String get alpineAddTask => 'إضافة خدمة';

  @override
  String get alpineOpenTerminal => 'فتح الطرفية';

  @override
  String get alpineNoTasksDesc =>
      'لا توجد خدمات بعد. أضف أمرا يجب أن يستمر في العمل، مثل `python app.py` أو `node server.js`.';

  @override
  String get alpineBootOnAppOpen => 'تبدأ مع التطبيق';

  @override
  String get alpineNotEnabled => 'غير مفعل';

  @override
  String get alpineRunning => 'قيد التشغيل';

  @override
  String get alpineStartNow => 'بدء';

  @override
  String get alpineEdit => 'تعديل';

  @override
  String get alpineVersionDetected => 'تم اكتشاف الإصدار';

  @override
  String get alpineVersionNotFound => 'غير مكتشف';

  @override
  String get alpineTaskNameHint => 'أدخل اسم الخدمة';

  @override
  String get alpineCommandHint => 'أدخل أمر البدء';

  @override
  String get alpineEditBootTask => 'تعديل الخدمة';

  @override
  String get alpineAddBootTask => 'إضافة خدمة';

  @override
  String get alpineTaskName => 'اسم الخدمة';

  @override
  String get alpineTaskNameExample => 'مثال: خدمة API محلية';

  @override
  String get alpineStartCommand => 'أمر البدء';

  @override
  String get alpineCommandExample => 'مثال: python app.py أو pnpm start';

  @override
  String get alpineWorkDir => 'مجلد العمل';

  @override
  String get alpineBootAutoStart => 'تشغيل تلقائي عند فتح Omnibot';

  @override
  String get alpineDevEnv => 'بيئة التطوير';

  @override
  String get alpineAiAgent => 'وكيل الذكاء الاصطناعي';

  @override
  String get alpineEnvConfig => 'إعداد البيئة';

  @override
  String alpineWorkDirValue(Object dir) {
    return 'مجلد العمل: $dir';
  }

  @override
  String get workspaceEmbeddingRetrieval =>
      'الاسترجاع بالتضمين الدلالي للذاكرة';

  @override
  String get chatHistoryStartConversation => 'بدء محادثة';

  @override
  String get homeDrawerSearching => 'جارٍ البحث في المحادثات...';

  @override
  String get homeDrawerNoResults => 'لم يتم العثور على محادثات مطابقة';

  @override
  String get homeDrawerSearchHint2 =>
      'جرّب كلمات مفتاحية أقصر أو أعد صياغة بحثك';

  @override
  String get homeDrawerSearchResults => 'نتائج البحث';

  @override
  String get homeDrawerResultCount => 'نتيجة';

  @override
  String get homeDrawerScheduled => 'مجدول';

  @override
  String get agentGroupChatYou => 'أنت';

  @override
  String get agentGroupChatFormerMember => 'عضو سابق';

  @override
  String get agentGroupChatEmpty => 'لا توجد رسائل بعد. اكتب شيئًا للبدء.';

  @override
  String get agentGroupChatInputHint => 'راسل المجموعة، واستخدم @ للإشارة';

  @override
  String get agentGroupChatSend => 'إرسال';

  @override
  String agentGroupChatAnswering(String name) {
    return '$name يجيب الآن';
  }

  @override
  String agentGroupChatTurns(int used, int max) {
    return '$used من $max أدوار';
  }

  @override
  String get agentGroupChatStop => 'إيقاف';

  @override
  String get agentGroupChatResume => 'استئناف';

  @override
  String agentGroupChatConsent(String name) {
    return 'الرد التالي من $name، وهو وكيل مختلف. سيتلقى رسائل قد تحتوي على بيانات شخصية. الضغط على «استئناف» يسمح بذلك حتى رسالتك التالية.';
  }

  @override
  String agentGroupChatApproval(String name) {
    return '$name بانتظار موافقتك';
  }

  @override
  String get agentGroupChatOpenConversation => 'فتح المحادثة';

  @override
  String agentGroupChatPassed(String name) {
    return 'ليس لدى $name ما يضيفه';
  }

  @override
  String get agentGroupChatMessageFailed => 'فشلت هذه الرسالة.';

  @override
  String get agentGroupChatMute => 'كتم';

  @override
  String get agentGroupChatUnmute => 'إلغاء الكتم';

  @override
  String get agentGroupChatRename => 'إعادة تسمية';

  @override
  String get agentGroupChatRemove => 'إزالة';

  @override
  String agentGroupChatRemoveConfirm(String name) {
    return 'هل تريد إزالة $name من المجموعة؟ ستُؤرشف محادثة العضو.';
  }

  @override
  String get agentGroupChatDelete => 'حذف المجموعة';

  @override
  String get agentGroupChatDeleteConfirm =>
      'ستُحذف المجموعة ورسائلها، وستُؤرشف محادثات الأعضاء.';

  @override
  String get agentGroupChatNobodyAnswers =>
      'كل الوكلاء الذين تسألهم هذه الرسالة مكتومون. ألغِ كتم أحدهم أو أشر إلى وكيل آخر.';

  @override
  String get agentGroupChatActionFailed => 'لم ينجح ذلك. حاول مرة أخرى.';

  @override
  String get agentGroupsTitle => 'محادثات جماعية';

  @override
  String get agentGroupsEmpty => 'لا توجد محادثات جماعية بعد.';

  @override
  String get agentGroupsUnavailable =>
      'المحادثات الجماعية غير متاحة في هذا الإصدار من التطبيق.';

  @override
  String get agentGroupsLoadFailed => 'تعذر تحميل المحادثات الجماعية.';

  @override
  String get agentGroupsRetry => 'إعادة المحاولة';

  @override
  String get agentGroupsStateRunning => 'قيد التشغيل';

  @override
  String get agentGroupsStateApproval => 'بانتظار الموافقة';

  @override
  String get agentGroupsStatePaused => 'متوقفة مؤقتًا';

  @override
  String get agentGroupNew => 'مجموعة جديدة';

  @override
  String get agentGroupEdit => 'تعديل المجموعة';

  @override
  String get agentGroupTitleLabel => 'اسم المجموعة';

  @override
  String get agentGroupTitleRequired => 'أدخل اسمًا للمجموعة.';

  @override
  String get agentGroupMembers => 'الأعضاء';

  @override
  String get agentGroupMembersHint =>
      'اختر من 2 إلى 6 وكلاء. يمكن للوكيل نفسه الانضمام أكثر من مرة.';

  @override
  String get agentGroupMemberName => 'الاسم';

  @override
  String get agentGroupMemberRole => 'الدور (اختياري)';

  @override
  String get agentGroupNameRequired => 'أدخل اسمًا.';

  @override
  String get agentGroupNameDuplicate => 'يستخدم عضو آخر هذا الاسم.';

  @override
  String get agentGroupRemoveMember => 'إزالة العضو';

  @override
  String get agentGroupAddAgent => 'إضافة وكيل';

  @override
  String get agentGroupAgentUnavailable =>
      'لا يمكن لهذا الوكيل الانضمام إلى مجموعة.';

  @override
  String get agentGroupAgentsLoadFailed => 'تعذر تحميل الوكلاء.';

  @override
  String get agentGroupTurnPolicy => 'من يرد';

  @override
  String get agentGroupPolicyMention => 'عند الإشارة';

  @override
  String get agentGroupPolicyMentionHint =>
      'يرد الوكلاء الذين تشير إليهم بعلامة @. وبدون إشارة، يرد كل وكيل غير مكتوم.';

  @override
  String get agentGroupPolicyRoundRobin => 'بالتناوب';

  @override
  String get agentGroupPolicyRoundRobinHint => 'يرد الوكلاء واحدًا تلو الآخر.';

  @override
  String get agentGroupMaxTurns => 'حد الأدوار';

  @override
  String get agentGroupMaxTurnsHint => 'أقصى عدد من ردود الوكلاء قبل التوقف.';

  @override
  String get agentGroupTokenBudget => 'حد الرموز (اختياري)';

  @override
  String get agentGroupTokenBudgetNone => 'بلا حد';

  @override
  String get agentGroupCreate => 'إنشاء المجموعة';

  @override
  String get agentGroupSave => 'حفظ';

  @override
  String get agentGroupSaveFailed => 'تعذر حفظ المحادثة الجماعية.';

  @override
  String get homeDrawerScheduledTasks => 'المهام المجدولة';

  @override
  String get scheduleTaskAskBeforePrivileged =>
      'السؤال قبل الإجراءات ذات الامتيازات';

  @override
  String get scheduleTaskCreate => 'مهمة مجدولة جديدة';

  @override
  String get scheduleTaskTitleLabel => 'العنوان';

  @override
  String get scheduleTaskPromptLabel => 'الموجّه';

  @override
  String get scheduleTaskPromptRequired => 'مطلوب: ما يجب أن يفعله الوكيل';

  @override
  String get homeDrawerPinnedConversations => 'المحادثات المثبتة';

  @override
  String get homeDrawerAgentSection => 'الوكيل';

  @override
  String get homeDrawerOmniAiSection => 'OmniAi';

  @override
  String get homeDrawerChatOnlySection => 'دردشة فقط';

  @override
  String get homeDrawerAgentNoProject => 'أخرى';

  @override
  String get homeDrawerGreeting => 'مرحباً!';

  @override
  String get homeDrawerWelcome => 'مرحباً بك في Omnibot';

  @override
  String get homeDrawerDawnGreeting => 'في وقت متأخر من الليل';

  @override
  String get homeDrawerDawnSub => 'ما زلت مستيقظاً؟';

  @override
  String get homeDrawerDawnGreeting2 => 'قبيل الفجر';

  @override
  String get homeDrawerDawnSub2 => 'استيقاظ مبكر، اعتنِ بنفسك!';

  @override
  String get homeDrawerDawnGreeting3 => 'منتصف ليل هادئ';

  @override
  String get homeDrawerDawnSub3 => 'تذكر أن تأخذ قسطاً من الراحة.';

  @override
  String get homeDrawerMorningGreeting => 'صباح الخير!';

  @override
  String get homeDrawerMorningSub => 'ابدأ يومك بنشاط';

  @override
  String get homeDrawerMorningGreeting2 => 'صباح النور!';

  @override
  String get homeDrawerMorningSub2 => 'بدأ يوم جديد';

  @override
  String get homeDrawerForenoonGreeting => 'ضحى مبارك!';

  @override
  String get homeDrawerForenoonSub => 'قم بإطالة سريعة للكتفين';

  @override
  String get homeDrawerForenoonGreeting2 => 'وتيرة رائعة!';

  @override
  String get homeDrawerForenoonSub2 => 'استمر على هذا النحو';

  @override
  String get homeDrawerLunchGreeting => 'وقت الغداء!';

  @override
  String get homeDrawerLunchSub => 'تناول وجبة جيدة';

  @override
  String get homeDrawerLunchGreeting2 => 'طاب ظهيرتك~';

  @override
  String get homeDrawerLunchSub2 => 'خذ استراحة قصيرة بعد الغداء';

  @override
  String get homeDrawerLunchGreeting3 => 'محتار ماذا تأكل؟';

  @override
  String get homeDrawerLunchSub3 => 'دع Omnibot يقترح عليك';

  @override
  String get homeDrawerAfternoonGreeting => 'وقت استراحة الشاي';

  @override
  String get homeDrawerAfternoonSub => 'أنت قادر على ذلك!';

  @override
  String get homeDrawerAfternoonGreeting2 => 'أرح نظرك قليلاً';

  @override
  String get homeDrawerAfternoonSub2 => 'جدد نشاط عينيك للحظة';

  @override
  String get homeDrawerEveningGreeting => 'خذ وقتك في طريق العودة';

  @override
  String get homeDrawerEveningSub => 'استرخِ هذه الليلة';

  @override
  String get homeDrawerEveningGreeting2 => 'نسيم المساء';

  @override
  String get homeDrawerEveningSub2 => 'شعور لطيف، أليس كذلك؟';

  @override
  String get homeDrawerEveningGreeting3 => 'يوم طويل اليوم';

  @override
  String get homeDrawerEveningSub3 => 'كافئ نفسك بوجبة شهية';

  @override
  String get homeDrawerNightGreeting => 'مساء الخير!';

  @override
  String get homeDrawerNightSub => 'استمتع بوقتك الخاص';

  @override
  String get homeDrawerNightGreeting2 => 'الليل يرخِي سدوله';

  @override
  String get homeDrawerNightSub2 => 'استعد للنوم باكراً';

  @override
  String get homeDrawerNightGreeting3 => 'حان وقت الراحة';

  @override
  String get homeDrawerNightSub3 => 'دع Omnibot يضبط لك منبهاً';

  @override
  String get homeDrawerLateNightGreeting => 'ضع الهاتف جانباً ونم باكراً';

  @override
  String get homeDrawerLateNightSub => 'اشحن طاقتك للغد';

  @override
  String get homeDrawerLateNightGreeting2 => 'تأخر الوقت';

  @override
  String get homeDrawerLateNightSub2 => 'تمنى لليوم ليلة سعيدة';

  @override
  String get dialogCancel => 'إلغاء';

  @override
  String get dialogConfirm => 'تأكيد';

  @override
  String get dialogOk => 'حسناً';

  @override
  String get dialogLoading => 'جارٍ التحميل';

  @override
  String get dialogPleaseWait => 'يرجى الانتظار...';

  @override
  String get webviewDownloading => 'جارٍ التنزيل، يرجى الانتظار...';

  @override
  String get webviewDownloadStarted => 'بدأ التنزيل...';

  @override
  String get webviewImageSaved => 'تم حفظ الصورة في المعرض';

  @override
  String get webviewFileSavedDownloads => 'تم حفظ الملف في التنزيلات';

  @override
  String webviewFileSaved(Object fileName) {
    return 'تم تنزيل الملف: $fileName';
  }

  @override
  String get webviewDownloadFailed => 'فشل التنزيل';

  @override
  String get webviewBrowse => 'متصفح الويب';

  @override
  String get webviewRefresh => 'تحديث';

  @override
  String get webviewLoadFailed => 'فشل تحميل الصفحة';

  @override
  String get webviewUnknownError => 'خطأ غير معروف';

  @override
  String get webviewReload => 'إعادة التحميل';

  @override
  String get openclawBaseUrlEmpty =>
      'رابط Base URL لـ OpenClaw فارغ، يرجى إعداده أولاً';

  @override
  String get openclawConnected =>
      'تم الاتصال بـ OpenClaw بنجاح، وبروتوكول Gateway سليم';

  @override
  String get openclawConnectedNoChallenge =>
      'تم الاتصال بـ OpenClaw لكن لم يُستلم التحدي، تحقق من إصدار Gateway';

  @override
  String get openclawTimeout =>
      'انتهت مهلة الاتصال بـ OpenClaw، تحقق من عنوان الخدمة والشبكة';

  @override
  String openclawFailed(Object error) {
    return 'فشل الاتصال بـ OpenClaw: $error';
  }

  @override
  String get chatHistoryExpandAll => 'توسيع كل التواريخ';

  @override
  String get chatHistoryCollapseAll => 'طي كل التواريخ';

  @override
  String chatHistoryMessageCount(Object count) {
    return '$count رسالة';
  }

  @override
  String get chatHistoryUntitled => 'محادثة بدون عنوان';

  @override
  String authContinueTaskRequires(Object permissions) {
    return 'تتطلب متابعة المهمة فقط: $permissions';
  }

  @override
  String get authSetPermissions => 'تعيين الأذونات';

  @override
  String get authPermissionsSafe => 'لا تقلق، يمكنك سحب هذه الأذونات في أي وقت';

  @override
  String get authCheckingPermissions => 'جارٍ فحص الأذونات...';

  @override
  String get authContinueTask => 'متابعة المهمة';

  @override
  String get permissionAccessibility => 'إذن إمكانية الوصول';

  @override
  String get permissionAccessibilityAndroidGui =>
      'إذن إمكانية الوصول لواجهة Android';

  @override
  String get backupTitle => 'التصدير والاستيراد';

  @override
  String get backupSubtitle =>
      'نسخ المزودين والأدوات والإعدادات احتياطيًا أو استعادتها';

  @override
  String get backupExportSection => 'تصدير';

  @override
  String get backupImportSection => 'استيراد';

  @override
  String get backupEverything => 'الكل';

  @override
  String get backupCategoryProviders => 'مزودو النماذج';

  @override
  String get backupCategoryMcp => 'خوادم MCP';

  @override
  String get backupCategoryModels => 'إعدادات النماذج';

  @override
  String get backupCategorySettings => 'إعدادات التطبيق';

  @override
  String get backupCategoryVariables => 'متغيرات البيئة';

  @override
  String get backupIncludeSecrets => 'تضمين الأسرار';

  @override
  String get backupSecretsHint =>
      'بدون الأسرار لا تُحفظ مفاتيح API والرموز وقيم المتغيرات. مع الأسرار يُشفَّر الملف بكلمة مرورك، ولا يمكن استعادتها إذا فُقدت.';

  @override
  String get backupPassword => 'كلمة المرور';

  @override
  String get backupPasswordRepeat => 'أعد إدخال كلمة المرور';

  @override
  String get backupPasswordTitle => 'هذه النسخة مشفرة';

  @override
  String get backupPasswordTooShort =>
      'يجب أن تتكون كلمة المرور من 8 أحرف على الأقل';

  @override
  String get backupPasswordMismatch => 'كلمتا المرور غير متطابقتين';

  @override
  String get backupExportAction => 'تصدير إلى ملف';

  @override
  String get backupExported => 'تم حفظ النسخة الاحتياطية';

  @override
  String get backupChooseFile => 'اختيار ملف النسخة الاحتياطية';

  @override
  String get backupImportHint => 'سترى التغييرات قبل استيراد أي شيء.';

  @override
  String get backupPreviewTitle => 'استيراد هذه النسخة؟';

  @override
  String get backupNoOverwrites => 'لن تُستبدل أي إدخالات حالية.';

  @override
  String get backupOverwrites => 'ستُستبدل هذه الإدخالات:';

  @override
  String get backupWarnings => 'يرجى الانتباه:';

  @override
  String get backupMcpWarning =>
      'ستتغير خوادم MCP وسيُقطع اتصال الوكلاء قيد التشغيل.';

  @override
  String get backupImportAction => 'استيراد';

  @override
  String get backupContinue => 'متابعة';

  @override
  String get backupCancel => 'إلغاء';

  @override
  String get backupOk => 'موافق';

  @override
  String get backupImported => 'تم استيراد النسخة الاحتياطية';

  @override
  String get backupImportFailed => 'فشل الاستيراد';

  @override
  String get backupRestartHint => 'أعد تشغيل التطبيق لتطبيق كل التغييرات.';

  @override
  String get backupWarningInvalid => 'إدخال غير صالح، تم تخطيه';

  @override
  String get backupWarningAccount => 'مزود مرتبط بحساب، سجّل الدخول من جديد';

  @override
  String get backupWarningProviderMissing => 'مزود النموذج غير موجود';

  @override
  String get backupWarningCredential => 'أدخل المفتاح من جديد';

  @override
  String get backupWarningVariable => 'أدخل القيمة من جديد';

  @override
  String get backupWarningBuiltin => 'سيُستخدم الخيار المدمج بدلاً منه';

  @override
  String get backupErrorNotABackup => 'هذا الملف ليس نسخة احتياطية من OmniBot';

  @override
  String get backupErrorVersion => 'تتطلب هذه النسخة إصدارًا أحدث من التطبيق';

  @override
  String get backupErrorCorrupt => 'ملف النسخة الاحتياطية تالف';

  @override
  String get backupErrorWrongPassword => 'كلمة مرور خاطئة أو تم تعديل الملف';

  @override
  String get backupErrorWrite => 'فشل الاستيراد وتمت استعادة إعداداتك السابقة.';

  @override
  String get backupErrorRestore =>
      'فشل الاستيراد وتعذرت استعادة إعداداتك السابقة بالكامل. تحقق من إعداداتك.';

  @override
  String get backupErrorGeneric => 'فشلت عملية النسخ الاحتياطي';

  @override
  String chatQueueCount(Object count) {
    return '$count في قائمة الانتظار';
  }

  @override
  String get chatQueuePaused => 'قائمة الانتظار متوقفة مؤقتًا';

  @override
  String get chatQueueSendNow => 'إرسال الآن';

  @override
  String get chatQueueEdit => 'تعديل الرسالة المنتظرة';

  @override
  String get chatQueueRemove => 'إزالة من قائمة الانتظار';

  @override
  String get chatQueueAttachment => 'مرفق';

  @override
  String get chatQueueAdded => 'تمت إضافة الرسالة إلى قائمة الانتظار.';

  @override
  String get chatQueueAlreadySent => 'تم إرسال هذه الرسالة بالفعل.';

  @override
  String get chatQueueSentToTask =>
      'تم الإرسال. سيقرأها الوكيل في خطوته التالية.';

  @override
  String get chatQueueUnavailable =>
      'تعذرت إضافة الرسالة إلى قائمة الانتظار. انتظر انتهاء الرد الحالي.';

  @override
  String get chatQueueNext => 'إضافة إلى قائمة الانتظار';

  @override
  String get chatQueueSteer => 'توجيه';

  @override
  String get chatQueueHint => 'أضف رسالة متابعة…';

  @override
  String get chatStopAndSend => 'إيقاف وإرسال الآن';

  @override
  String get chatQueueNextDescription => 'يرسل رسالتك بعد انتهاء الرد الحالي';

  @override
  String get chatQueueSteerDescription =>
      'يضيف رسالتك إلى المهمة الجارية، أو يضعها في قائمة الانتظار إذا لم يقبلها الوكيل';

  @override
  String get chatStopAndSendDescription => 'يوقف المهمة الحالية ثم يرسل رسالتك';

  @override
  String get chatBusySendSetDefault => 'تعيين كافتراضي';

  @override
  String get settingsDefaultAgentTitle => 'الوكيل الافتراضي';

  @override
  String get settingsDefaultAgentSubtitle =>
      'تبدأ به المحادثات الجديدة والشاشة الرئيسية';

  @override
  String get settingsDefaultAgentBuiltIn => 'Omnibot';

  @override
  String get settingsDefaultAgentPureChat => 'دردشة فقط';

  @override
  String get settingsBusySendTitle => 'أثناء عمل الوكيل';

  @override
  String get settingsBusySendFollowDefault => 'استخدام الافتراضي';

  @override
  String get chatSteerQueuedInstead =>
      'لا يمكن الإضافة إلى هذه المهمة الآن. أُضيفت الرسالة إلى قائمة الانتظار.';

  @override
  String get chatStopFailedQueued =>
      'تعذر إيقاف المهمة الحالية. أُضيفت الرسالة إلى قائمة الانتظار.';

  @override
  String get chatSteeringWaiting => 'بانتظار الإضافة';

  @override
  String get chatSteeringUnconfirmed => 'رسالة المتابعة بانتظار التأكيد';

  @override
  String get chatSteeringReviewed => 'تمت المراجعة';

  @override
  String get chatSteeringCheck => 'تحقق من المحادثة قبل الإرسال مرة أخرى.';

  @override
  String get vscreenTitle => 'الشاشة الافتراضية';

  @override
  String get vscreenSubtitle =>
      'السماح للوكلاء باستخدام التطبيقات على شاشة خاصة';

  @override
  String get vscreenSwitchDesc =>
      'يستخدم الوكلاء التطبيقات على شاشة خاصة وتبقى شاشتك لك.';

  @override
  String get vscreenUnavailable =>
      'تحتاج الشاشة الافتراضية إلى Shizuku أو صلاحية الجذر.';

  @override
  String get vscreenOpenPermissions => 'فتح الأذونات';

  @override
  String get vscreenLoadFailed => 'تعذر تحميل الشاشة الافتراضية.';

  @override
  String get vscreenRetry => 'إعادة المحاولة';

  @override
  String get vscreenActionFailed => 'لم ينجح ذلك. حاول مرة أخرى.';

  @override
  String get vscreenNoApp => 'لا يوجد تطبيق مفتوح';

  @override
  String vscreenOwner(String name) {
    return 'يستخدمها $name';
  }

  @override
  String vscreenLastAction(String action) {
    return 'آخر إجراء: $action';
  }

  @override
  String get vscreenYouControl => 'أنت المتحكم الآن والوكيل ينتظر.';

  @override
  String get vscreenTakeControl => 'تولي التحكم';

  @override
  String get vscreenHandBack => 'إعادة التحكم';

  @override
  String get vscreenStop => 'إيقاف';

  @override
  String vscreenPictureLabel(String app) {
    return 'صورة مباشرة للشاشة الافتراضية: $app';
  }

  @override
  String get vscreenNoPicture => 'لا توجد صورة';

  @override
  String get vscreenBlockedTitle => 'هذا التطبيق محظور';

  @override
  String get vscreenBlockedDesc => 'لا تظهر صورته ولا يمكن للوكلاء استخدامه.';

  @override
  String get vscreenTextHint => 'النص المراد كتابته';

  @override
  String get vscreenSendText => 'إرسال النص';

  @override
  String get vscreenKeyBack => 'رجوع';

  @override
  String get vscreenKeyRecents => 'التطبيقات الأخيرة';

  @override
  String get vscreenKeyDelete => 'حذف';

  @override
  String get vscreenKeyEnter => 'إدخال';

  @override
  String get vscreenBlockedApps => 'التطبيقات المحظورة';

  @override
  String get vscreenBlockedAppsDesc =>
      'لا يمكن للوكلاء فتح هذه التطبيقات أو رؤيتها.';

  @override
  String get vscreenBlockApp => 'حظر تطبيق';

  @override
  String get vscreenSearchApps => 'البحث عن تطبيقات';

  @override
  String get vscreenNoApps => 'لم يتم العثور على تطبيقات';

  @override
  String get vscreenAppsLoadFailed => 'تعذر تحميل التطبيقات.';

  @override
  String get vscreenAlwaysBlocked => 'محظور دائمًا';

  @override
  String vscreenUnblockApp(String name) {
    return 'إلغاء حظر $name';
  }

  @override
  String vscreenUnblockTitle(String name) {
    return 'إلغاء حظر $name؟';
  }

  @override
  String get vscreenUnblockDesc =>
      'سيتمكن الوكلاء عندها من فتح هذا التطبيق ورؤية محتواه.';

  @override
  String get vscreenUnblock => 'إلغاء الحظر';

  @override
  String get agentFeedbackTitle => 'الملاحظات';

  @override
  String get agentFeedbackDescription =>
      'ملاحظات من تقييماتك. تُرسل الملاحظات المفعّلة التي تحتوي على نص إلى الوكلاء مع الموجّه.';

  @override
  String get agentFeedbackEmpty => 'قيّم إجابة في محادثة لإضافة ملاحظة هنا.';

  @override
  String get chatReplyMore => 'إجراءات أخرى';

  @override
  String get chatReplyCopy => 'نسخ';

  @override
  String get chatReplyRegenerate => 'إعادة التوليد';

  @override
  String get chatReplyShorter => 'أقصر';

  @override
  String get chatReplyEasier => 'أسهل فهمًا';

  @override
  String get chatReplyChangeStyle => 'تغيير الأسلوب';

  @override
  String get chatReplyDetailed => 'أكثر تفصيلاً';

  @override
  String get chatReplyBullets => 'نقاط';

  @override
  String get chatReplySteps => 'خطوة بخطوة';

  @override
  String get chatReplyFriendly => 'ودّي';

  @override
  String get chatReplyFormal => 'رسمي';

  @override
  String get chatReplyBranch => 'إنشاء فرع من هنا';

  @override
  String get chatMessageDelete => 'حذف';

  @override
  String get chatDeleteTurnTitle => 'حذف الرسالة والرد؟';

  @override
  String get chatDeleteReplyTitle => 'حذف الرد؟';

  @override
  String get chatDeleteTurnBody =>
      'سيؤدي هذا إلى حذف رسالتك والرد عليها. لا يمكن التراجع عن ذلك. يبدأ الوكيل جلسة جديدة من الرسائل المتبقية.';

  @override
  String get chatDeleteReplyBody =>
      'سيؤدي هذا إلى حذف الرد فقط. تبقى رسالتك. لا يمكن التراجع عن ذلك. يبدأ الوكيل جلسة جديدة من الرسائل المتبقية.';

  @override
  String chatDeleteFailed(Object reason) {
    return 'تعذّر الحذف: $reason';
  }

  @override
  String get chatDeleteHistoryUnavailable => 'تعذّر تحميل الرسائل الأقدم';

  @override
  String get chatBranchOpened => 'تم فتح الفرع';

  @override
  String chatBranchFailed(Object reason) {
    return 'تعذّر إنشاء الفرع: $reason';
  }

  @override
  String chatStylePromptLast(Object style) {
    return 'أعد كتابة ردك الأخير: $style. لا تشغّل أي أدوات ولا تكرر العمل. أجب بلغة الرد الأصلي نفسها.';
  }

  @override
  String chatStylePromptEarlier(Object style) {
    return 'أعد كتابة ردك السابق الذي يبدأ بالاقتباس أدناه: $style. لا تشغّل أي أدوات ولا تكرر العمل. أجب بلغة الرد الأصلي نفسها.';
  }

  @override
  String get chatStyleShorter => 'أقصر، النقاط الأساسية فقط';

  @override
  String get chatStyleEasier => 'أسهل فهمًا، بكلمات بسيطة ودون مصطلحات متخصصة';

  @override
  String get chatStyleDetailed => 'أكثر تفصيلاً، مع شروحات وأمثلة';

  @override
  String get chatStyleBullets => 'على شكل قائمة نقاط';

  @override
  String get chatStyleSteps => 'على شكل تعليمات خطوة بخطوة';

  @override
  String get chatStyleFriendly => 'بأسلوب ودّي وغير رسمي';

  @override
  String get chatStyleFormal => 'بأسلوب رسمي ومهني';

  @override
  String get agentFeedbackGood => 'إجابة جيدة';

  @override
  String get agentFeedbackBad => 'إجابة سيئة';

  @override
  String get agentFeedbackNoteHint =>
      'ما الذي يجب أن يتذكره الوكلاء؟ (اختياري)';

  @override
  String get agentFeedbackNoNote => 'لا توجد ملاحظة، لذلك لا تُرسل إلى الوكلاء';

  @override
  String get agentFeedbackOnlyThisAgent => 'لهذا الوكيل فقط';

  @override
  String get agentFeedbackSave => 'حفظ';

  @override
  String get agentFeedbackDelete => 'حذف';

  @override
  String get agentFeedbackSaveFailed => 'تعذّر حفظ الملاحظات';

  @override
  String get agentFeedbackLoadFailed => 'تعذّر تحميل الملاحظات';

  @override
  String get advancedTitle => 'متقدم';

  @override
  String get advancedWarning =>
      'تغيّر هذه القيم طريقة عمل الوكلاء على هذا الجهاز. قد تجعلها القيم غير المناسبة بطيئة أو غير موثوقة. أعد القيمة الافتراضية إذا توقف شيء عن العمل.';

  @override
  String get advancedSearchHint => 'البحث في الإعدادات';

  @override
  String get advancedNoMatch => 'لا توجد إعدادات مطابقة';

  @override
  String get advancedLoadFailed => 'تعذّر التحميل. اضغط لإعادة المحاولة.';

  @override
  String advancedDefault(String value) {
    return 'الافتراضي $value';
  }

  @override
  String advancedRange(String min, String max) {
    return 'النطاق $min–$max';
  }

  @override
  String get advancedAppliesLive => 'يسري فورًا';

  @override
  String get advancedAppliesNextTurn => 'يسري من الرسالة التالية';

  @override
  String get advancedAppliesAgentRestart => 'يسري بعد إعادة تشغيل الوكيل';

  @override
  String advancedAdjusted(String value, String min, String max) {
    return 'تم الضبط على $value. المسموح: $min–$max.';
  }

  @override
  String get advancedOn => 'تشغيل';

  @override
  String get advancedOff => 'إيقاف';

  @override
  String get advancedSave => 'حفظ';

  @override
  String get advancedReset => 'استعادة الافتراضي';

  @override
  String get advancedResetAll => 'إعادة ضبط الكل';

  @override
  String get advancedResetAllConfirm =>
      'هل تريد إعادة كل القيم في هذه الصفحة إلى الافتراضي؟';

  @override
  String get agentQuestionAnswer => 'إجابة';

  @override
  String get agentQuestionAnswered => 'تمت الإجابة';

  @override
  String get agentQuestionDismiss => 'تجاهل';

  @override
  String get agentQuestionNext => 'التالي';

  @override
  String get agentQuestionRecommended => 'موصى به';

  @override
  String get agentQuestionSelectMany => 'اختر كل ما ينطبق';

  @override
  String get agentQuestionSendFailed => 'لم يتم إرسال الرد. حاول مرة أخرى.';

  @override
  String get agentQuestionSubmit => 'إرسال';

  @override
  String get agentQuestionTypeAnswer => 'اكتب إجابتك';

  @override
  String get diagnosticsCopy => 'نسخ التشخيص';

  @override
  String get diagnosticsCopied => 'تم نسخ التشخيص';

  @override
  String get diagnosticsOverlay => 'طبقة الأداء';

  @override
  String get diagnosticsOverlayHint =>
      'تعرض مخططات زمن الإطارات حتى إعادة تشغيل التطبيق.';

  @override
  String get serviceStateStopped => 'متوقفة';

  @override
  String get serviceStateUnhealthy => 'غير سليمة';

  @override
  String get serviceStateRestarting => 'تتم إعادة التشغيل';

  @override
  String get serviceStateGaveUp => 'توقفت المحاولات';

  @override
  String serviceRestartCount(int count) {
    return 'مرات إعادة التشغيل: $count';
  }

  @override
  String get serviceStop => 'إيقاف';

  @override
  String get serviceRestart => 'إعادة التشغيل';

  @override
  String get serviceStopFailed => 'تعذر إيقاف الخدمة';

  @override
  String get serviceRestartFailed => 'تعذرت إعادة تشغيل الخدمة';

  @override
  String get serviceGaveUpDesc =>
      'توقفت المراقبة بعد محاولات إعادة تشغيل كثيرة.';

  @override
  String serviceExitCode(int code) {
    return 'رمز الخروج $code.';
  }

  @override
  String get serviceStartAfterReboot => 'البدء بعد إعادة تشغيل الجهاز';

  @override
  String get serviceStartAfterRebootDesc =>
      'يشمل الخدمات المفعلة التي تعمل مراقبتها.';

  @override
  String get serviceStartAfterRebootFailed => 'تعذر تغيير إعداد إعادة التشغيل';

  @override
  String get serviceWatchdog => 'المراقبة';

  @override
  String get serviceWatchdogDesc =>
      'تعيد تشغيل الخدمة عند تعطلها أو فشل فحص سلامتها. الخدمة التي تنتهي بشكل طبيعي تبقى متوقفة.';

  @override
  String get serviceRestartDelay => 'مهلة إعادة التشغيل (بالثواني)';

  @override
  String get serviceRestartDelayHelp =>
      'الانتظار قبل أول إعادة تشغيل، ثم تطول المدة لاحقا.';

  @override
  String get serviceMaxRestarts => 'أقصى عدد للمرات';

  @override
  String get serviceWindowMinutes => 'خلال (بالدقائق)';

  @override
  String get serviceMaxRestartsHelp =>
      'إذا زاد العدد عن ذلك خلال هذه المدة، تتوقف المراقبة عن المحاولة.';

  @override
  String get serviceHealthCheck => 'فحص السلامة';

  @override
  String get serviceHealthNone => 'بدون';

  @override
  String get serviceHealthTcp => 'المنفذ';

  @override
  String get serviceHealthHttp => 'URL';

  @override
  String get serviceHealthCommand => 'أمر';

  @override
  String get serviceHealthTcpHelp =>
      'سليمة عندما يقبل هذا المنفذ على الجهاز الاتصال.';

  @override
  String get serviceHealthHttpHelp => 'سليمة عندما يستجيب العنوان دون خطأ.';

  @override
  String get serviceHealthCheckCommand => 'أمر الفحص';

  @override
  String get serviceHealthCommandHelp =>
      'سليمة عندما ينتهي الأمر برمز الخروج 0.';

  @override
  String get serviceHealthInterval => 'الفحص كل (بالثواني)';

  @override
  String get serviceHealthFailures => 'مرات الفشل قبل إعادة التشغيل';

  @override
  String get serviceHealthFailuresHelp =>
      'عدد مرات الفشل المتتالية التي تؤدي إلى إعادة التشغيل.';

  @override
  String serviceRangeError(int min, int max) {
    return 'أدخل رقما من $min إلى $max';
  }

  @override
  String get serviceUrlError => 'أدخل عنوان http أو https صالحا';

  @override
  String get serviceHealthCommandError => 'أدخل أمر الفحص';

  @override
  String get serviceRestartNowTitle => 'إعادة التشغيل الآن؟';

  @override
  String serviceRestartNowDesc(String name) {
    return 'ستستخدم \"$name\" الأمر أو المجلد الجديد بعد إعادة التشغيل.';
  }

  @override
  String get serviceRestartLater => 'لاحقا';

  @override
  String get speechTitle => 'الكلام';

  @override
  String get speechSubtitle => 'الإملاء وقراءة الردود بصوت عالٍ';

  @override
  String get speechDictation => 'الإملاء';

  @override
  String get speechDictationHint => 'انقر للإملاء أو اضغط مطولًا للتحدث';

  @override
  String speechDictationPrivacy(String name) {
    return 'يُرسل تسجيلك إلى $name عند انتهاء الإملاء.';
  }

  @override
  String get speechProvider => 'المزوّد';

  @override
  String get speechModel => 'النموذج';

  @override
  String get speechLanguage => 'اللغة';

  @override
  String get speechLanguageAuto => 'تلقائي';

  @override
  String get speechLanguageChinese => 'الصينية';

  @override
  String get speechLanguageJapanese => 'اليابانية';

  @override
  String get speechReadAloud => 'القراءة بصوت عالٍ';

  @override
  String get speechSceneModel => 'نموذج المشهد';

  @override
  String get speechCustomCurl => 'cURL مخصص';

  @override
  String get speechVoice => 'الصوت';

  @override
  String get speechVoiceOther => 'اسم صوت آخر';

  @override
  String get speechSpeed => 'السرعة';

  @override
  String get speechSpeedReset => 'إعادة ضبط السرعة';

  @override
  String get speechStyle => 'أسلوب التحدث';

  @override
  String get speechStyleHint => 'مثال: هادئ وودود';

  @override
  String get speechSaveText => 'حفظ';

  @override
  String get speechAutoPlay => 'قراءة الردود تلقائيًا';

  @override
  String get speechAutoPlayUnavailable => 'قم بإعداد القراءة أولًا';

  @override
  String speechReadAloudPrivacy(String name) {
    return 'يُرسل النص إلى $name عند تشغيل رد أو تفعيل القراءة التلقائية.';
  }

  @override
  String get speechPlaybackReady => 'يمكنك تشغيل الردود أو قراءتها تلقائيًا.';

  @override
  String get speechPlaybackUnbound =>
      'اختر مزوّدًا هنا أو نموذج مشهد لتشغيل الردود.';

  @override
  String get speechSceneLink => 'اختيار نموذج المشهد';

  @override
  String get speechApiKey => 'إعداد مفتاح API لمزوّد النماذج';

  @override
  String get speechApiKeyDesc => 'يستخدم الكلام مفاتيح مزوّدي النماذج لديك';

  @override
  String get speechProviderDeleted =>
      'المزوّد المحفوظ لم يعد موجودًا. اختر مزوّدًا آخر.';

  @override
  String speechProviderNotReady(String name) {
    return 'يحتاج $name إلى مفتاح API.';
  }

  @override
  String get speechNotSet => 'غير محدد';

  @override
  String get speechSaved => 'تم حفظ إعدادات الكلام';

  @override
  String speechSaveFailed(String error) {
    return 'تعذّر حفظ إعدادات الكلام: $error';
  }

  @override
  String get speechLoadFailed => 'تعذّر تحميل إعدادات الكلام.';

  @override
  String get speechRetry => 'إعادة المحاولة';

  @override
  String get speechModelSearch => 'ابحث أو أدخل معرّف نموذج';

  @override
  String speechModelUseId(String id) {
    return 'استخدام \"$id\"';
  }

  @override
  String get speechModelFetch => 'جلب النماذج';

  @override
  String get speechModelNone => 'لا توجد نماذج محفوظة لهذا المزوّد';

  @override
  String get speechModelNoMatch => 'لم يُعثر على نماذج';

  @override
  String get speechModelLikely => 'نموذج كلام';

  @override
  String get speechTestReadAloud => 'اختبار القراءة بصوت عالٍ';

  @override
  String get speechTestDictation => 'اختبار الإملاء';

  @override
  String get speechTestStop => 'إيقاف';

  @override
  String get speechTestSample => 'هكذا ستبدو ردودك عند قراءتها.';

  @override
  String speechTestListening(int seconds) {
    return 'جارٍ الاستماع… $seconds ث';
  }

  @override
  String get speechTestTranscribing => 'جارٍ التحويل إلى نص…';

  @override
  String get speechTestNothingHeard => 'لم يُسمع شيء';

  @override
  String get speechTestPermission =>
      'اسمح باستخدام الميكروفون لاختبار الإملاء.';

  @override
  String get speechTestFailed => 'فشل الاختبار. حاول مرة أخرى.';

  @override
  String get chatAttachPhotoLibrary => 'مكتبة الصور';

  @override
  String get chatAttachTakePhoto => 'التقاط صورة';

  @override
  String get chatAttachFilesAndApps => 'الملفات والتطبيقات';

  @override
  String get chatAttachFolder => 'مجلد';

  @override
  String get chatAttachCopying => 'جارٍ نسخ المرفق';

  @override
  String chatAttachCopyProgress(int files, String megabytes) {
    return 'الملفات: $files، $megabytes ميغابايت';
  }

  @override
  String get chatAttachFailed => 'تعذّرت إضافة المرفق. حاول مرة أخرى.';

  @override
  String chatAttachUnreadable(String name) {
    return 'تعذّرت قراءة $name. تحقّق من اتصال التطبيق المصدر.';
  }

  @override
  String get chatAttachNoPicker => 'لا يوجد منتقي ملفات على هذا الهاتف.';

  @override
  String get chatPhotoPermissionDenied =>
      'اسمح باستخدام الكاميرا من إعدادات التطبيق لالتقاط صورة.';

  @override
  String get chatPhotoNoCamera => 'لم يتم العثور على تطبيق كاميرا.';

  @override
  String chatFolderFileCount(int count) {
    return 'الملفات: $count';
  }

  @override
  String chatFolderSkipped(int count) {
    return 'ملفات أو مجلدات تعذّرت قراءتها: $count';
  }

  @override
  String get chatFolderLimitFiles =>
      'يحتوي المجلد على أكثر من 500 ملف. لم يُرفق شيء.';

  @override
  String get chatFolderLimitSize =>
      'حجم المجلد أكبر من 200 ميغابايت. لم يُرفق شيء.';

  @override
  String get chatFolderLimitDepth =>
      'يحتوي المجلد على أكثر من 12 مستوى. لم يُرفق شيء.';

  @override
  String get chatFolderLocalOnly =>
      'لا يمكن لهذا الوكيل قراءة مجلدات الهاتف. أزل المجلد أو أرفق ملفات منفردة.';
}
