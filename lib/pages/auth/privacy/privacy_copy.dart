/// In-app privacy notice from actual client behavior.
/// Does not invent legal entity, retention, or extra sharing.
class PrivacyCopy {
  PrivacyCopy._();

  static String bodyFor(String languageCode) {
    switch (languageCode) {
      case 'zh':
        return _zh;
      case 'my':
        return _my;
      default:
        return _en;
    }
  }

  static const _en =
      'Chen Guang is the customer app for CG-NET internet services. This notice describes data this app actually sends, stores, or displays. It does not invent a legal entity name, postal address, retention period, or advertising/sale practices, because those are not defined in this app.\n\n'
      'Account and identity. We send your phone number, OTP, password, username, profile name, CG-NET account number, broadband bind details, language, and service-account fields such as address and area when those features are used.\n\n'
      'Device. The app stores an install identifier and, on Android, may read Android ID for login-device checks. Device manufacturer/model, platform, and app version are sent as request headers.\n\n'
      'Notifications. After you sign in, a Firebase Cloud Messaging token is registered with CG-NET so the app can show announcements, promotions, and account alerts. Android 13+ asks for notification permission.\n\n'
      'Location. Approximate and precise location are requested only for new-installation applications (map picker and current location). Coordinates may be reverse-geocoded through the CG-NET API. Map tiles are loaded from OpenStreetMap when you open that map.\n\n'
      'Camera and files. Camera is used to scan top-up barcodes or QR codes and can attach complaint photos. Support chat can attach files. Images and files are sent to the CG-NET API for the selected feature.\n\n'
      'Payments. Package purchases, internet bill payment, and voucher/PIN top-up are processed by the CG-NET API. PINs and serials you enter are sent to CG-NET. This app does not use Google Play Billing.\n\n'
      'Support. Chat messages and service tickets (complaints, change plan, relocation, Wi-Fi password, installation) are sent to CG-NET.\n\n'
      'On-device storage. The sign-in token and cached profile use encrypted Android storage. Inbox, chat transcripts, language, and similar caches use app preferences. Android backup is disabled for this app.\n\n'
      'Sharing. CG-NET receives the data above. Google Firebase receives the FCM token to deliver push messages. OpenStreetMap receives map-tile requests when you use the installation map. The system share sheet is used only if you tap Share. This client does not include analytics, ads, or social-login SDKs.\n\n'
      'Account deactivation. Signed-in users can request deactivation from Account Setting. The app verifies password and OTP, then calls POST /customer/deactivate. Login is disabled and local session data is cleared. Deactivation keeps account data. CG-NET can restore a deactivated login. This client cannot verify whether CG-NET permanently deletes server-side personal data during deactivation.\n\n'
      'Account deletion. Signed-in users can request permanent deletion from Account Setting. The app verifies password and OTP, then calls POST /customer/delete. Login is disabled and local session data is cleared. A public deletion page is available at /account-deletion on the CG-NET website. Financial records may be retained without original personal identifiers. A legal retention period is not stated until it is confirmed. Deletion cannot be reversed by normal account reactivation.\n\n'
      'Contact. Use in-app support chat or the sign-in help contacts. A dedicated privacy email is not configured in this app.';

  static const _zh =
      'Chen Guang 是 CG-NET 互联网服务的客户应用。本说明仅描述本应用实际发送、存储或展示的数据，不编造公司法定名称、通讯地址、保存期限或广告/出售行为，因为这些未在本应用中定义。\n\n'
      '账户与身份。使用相关功能时，会发送手机号、OTP、密码、用户名、姓名、CG-NET 账号、宽带绑定信息、语言，以及地址、区域等服务账户字段。\n\n'
      '设备。应用会保存安装标识；在 Android 上可能读取 Android ID 用于登录设备校验。设备厂商/型号、平台和版本会作为请求头发送。\n\n'
      '通知。登录后会将 Firebase Cloud Messaging 令牌注册到 CG-NET，用于公告、优惠和账户提醒。Android 13+ 会请求通知权限。\n\n'
      '位置。仅在新装机申请（地图选点与当前位置）时请求大致/精确位置。坐标可能通过 CG-NET API 逆地理编码。打开该地图时会从 OpenStreetMap 加载瓦片。\n\n'
      '相机与文件。相机用于扫描充值条码/二维码，也可拍摄故障照片。客服聊天可附加文件。图片和文件会按所选功能发送到 CG-NET API。\n\n'
      '支付。套餐购买、网费缴纳和充值券/PIN 通过 CG-NET API 处理。您输入的 PIN 和序列号会发送给 CG-NET。本应用不使用 Google Play 结算。\n\n'
      '支持。聊天与服务工单（故障、改套餐、迁移、Wi-Fi 密码、装机）会发送给 CG-NET。\n\n'
      '本机存储。登录令牌和缓存资料使用 Android 加密存储。收件箱、聊天记录、语言等缓存在应用偏好中。本应用已关闭 Android 备份。\n\n'
      '共享。CG-NET 接收上述数据。Google Firebase 接收 FCM 令牌以投递推送。使用装机地图时 OpenStreetMap 会收到瓦片请求。仅在您点击分享时使用系统分享。本客户端不包含分析、广告或社交登录 SDK。\n\n'
      '账户停用。已登录用户可在账户设置中申请停用。应用会验证密码和验证码，然后调用 POST /customer/deactivate。登录将被停用并清除本地会话。停用会保留账户数据，CG-NET 可以恢复已停用的登录。本客户端无法核实停用时 CG-NET 是否永久删除服务器上的个人数据。\n\n'
      '账户删除。已登录用户可在账户设置中申请永久删除。应用会验证密码和验证码，然后调用 POST /customer/delete。登录将被停用并清除本地会话。CG-NET 网站提供公开删除页面 /account-deletion。财务记录可能在去除原始个人标识后保留。在确认之前不会写明法定保存期限。删除无法通过普通账户恢复来撤销。\n\n'
      '联系。请使用应用内客服聊天或登录帮助联系方式。本应用未配置专用隐私邮箱。';

  static const _my =
      'Chen Guang သည် CG-NET အင်တာနက်ဝန်ဆောင်မှုအတွက် ဖောက်သည်အက်ပ် ဖြစ်သည်။ ဤအကြောင်းအရာသည် အက်ပ်က အမှန်တကယ် ပို့၊ သိမ်း၊ ပြသသော ဒေတာကိုသာ ဖော်ပြသည်။ ကုမ္ပဏီတရားဝင်အမည်၊ လိပ်စာ၊ သိမ်းဆည်းကာလ သို့မဟုတ် ကြော်ငြာ/ရောင်းချမှု အလေ့အထများကို ဤအက်ပ်တွင် မသတ်မှတ်ထားသောကြောင့် မဖန်တီးပါ။\n\n'
      'အကောင့်နှင့် အထောက်အထား။ သက်ဆိုင်ရာ လုပ်ဆောင်ချက်များတွင် ဖုန်းနံပါတ်၊ OTP၊ လျှို့ဝှက်နံပါတ်၊ အသုံးပြုသူအမည်၊ ကိုယ်ရေးအမည်၊ CG-NET အကောင့်နံပါတ်၊ ဘရော့ဒ်ဘန်း ချိတ်ခြင်း၊ ဘာသာစကား၊ လိပ်စာနှင့် ဧရိယာ စသည့် ဝန်ဆောင်မှုအကောင့် အချက်အလက်များကို ပို့ပါသည်။\n\n'
      'စက်။ အက်ပ်သည် install identifier ကို သိမ်းသည်။ Android တွင် login စက်စစ်ဆေးရန် Android ID ကို ဖတ်နိုင်သည်။ စက်ထုတ်လုပ်သူ/မော်ဒယ်၊ ပလက်ဖောင်းနှင့် ဗားရှင်းကို request header အဖြစ် ပို့ပါသည်။\n\n'
      'အသိပေးချက်။ ဝင်ရောက်ပြီးနောက် Firebase Cloud Messaging token ကို CG-NET သို့ မှတ်ပုံတင်ပြီး ကြေညာချက်၊ ပရိုမိုရှင်းနှင့် အကောင့်သတိပေးချက်များ ပြသသည်။ Android 13+ တွင် notification ခွင့်ပြုချက် တောင်းသည်။\n\n'
      'တည်နေရာ။ တပ်ဆင်လျှောက်လွှာအသစ် (မြေပုံရွေးခြင်းနှင့် လက်ရှိတည်နေရာ) အတွက်သာ တည်နေရာ တောင်းသည်။ ကိုဩဒိနိတ်များကို CG-NET API ဖြင့် reverse-geocode လုပ်နိုင်သည်။ ထိုမြေပုံဖွင့်သည့်အခါ OpenStreetMap မှ tile များ ရယူသည်။\n\n'
      'ကင်မရာနှင့် ဖိုင်။ ကင်မရာကို top-up ဘားကုဒ်/QR စကန်ဖတ်ရန်နှင့် ညှိနှိုင်းချက်ဓာတ်ပုံ ပူးတွဲရန် သုံးသည်။ စကားပြောခန်းတွင် ဖိုင်ပူးတွဲနိုင်သည်။ ပုံနှင့်ဖိုင်များကို ရွေးထားသော လုပ်ဆောင်ချက်အတွက် CG-NET API သို့ ပို့သည်။\n\n'
      'ငွေပေးချေမှု။ ပက်ကေ့ချ်ဝယ်ခြင်း၊ အင်တာနက်ဘီလ်ပေးခြင်းနှင့် voucher/PIN top-up ကို CG-NET API က ဆောင်ရွက်သည်။ ထည့်သွင်းသော PIN နှင့် serial များကို CG-NET သို့ ပို့သည်။ ဤအက်ပ်သည် Google Play Billing မသုံးပါ။\n\n'
      'ပံ့ပိုးမှု။ စကားပြောခန်းနှင့် ဝန်ဆောင်မှုလက်မှတ်များ (ညှိနှိုင်းချက်၊ ပလန်ပြောင်း၊ ပြောင်းရွှေ့၊ Wi-Fi စကားဝှက်၊ တပ်ဆင်ခြင်း) ကို CG-NET သို့ ပို့သည်။\n\n'
      'စက်တွင်း သိမ်းဆည်းမှု။ ဝင်ရောက် token နှင့် cache လုပ်ထားသော ပရိုဖိုင်ကို Android စာဝှက်သိုလှောင်မှုတွင် သိမ်းသည်။ Inbox၊ စကားပြောမှတ်တမ်း၊ ဘာသာစကား စသည့် cache များကို app preferences တွင် သိမ်းသည်။ ဤအက်ပ်အတွက် Android backup ပိတ်ထားသည်။\n\n'
      'မျှဝေခြင်း။ အထက်ပါဒေတာကို CG-NET လက်ခံသည်။ Push ပို့ရန် Google Firebase သည် FCM token လက်ခံသည်။ တပ်ဆင်မြေပုံသုံးသည့်အခါ OpenStreetMap သည် tile တောင်းဆိုမှု လက်ခံသည်။ Share ကို နှိပ်မှသာ စနစ် share sheet သုံးသည်။ ဤ client တွင် analytics၊ ကြော်ငြာ သို့မဟုတ် social login SDK မပါပါ။\n\n'
      'အကောင့်ပိတ်သိမ်းခြင်း။ ဝင်ရောက်ထားသူများသည် Account Setting မှ ပိတ်သိမ်းရန် တောင်းနိုင်သည်။ အက်ပ်က လျှို့ဝှက်နံပါတ်နှင့် OTP စစ်ပြီး POST /customer/deactivate ခေါ်သည်။ Login ပိတ်ပြီး local session ရှင်းသည်။ ပိတ်သိမ်းခြင်းသည် အကောင့်ဒေတာကို ထိန်းသိမ်းထားသည်။ CG-NET က ပိတ်သိမ်းထားသော login ကို ပြန်ဖွင့်နိုင်သည်။ ပိတ်သိမ်းစဉ် ဆာဗာပေါ်ရှိ ကိုယ်ရေးဒေတာကို အပြီးဖျက်သည်ကို ဤ client က အတည်မပြုနိုင်ပါ။\n\n'
      'အကောင့်ဖျက်ခြင်း။ ဝင်ရောက်ထားသူများသည် Account Setting မှ အပြီးဖျက်ရန် တောင်းနိုင်သည်။ အက်ပ်က လျှို့ဝှက်နံပါတ်နှင့် OTP စစ်ပြီး POST /customer/delete ခေါ်သည်။ Login ပိတ်ပြီး local session ရှင်းသည်။ CG-NET ဝဘ်ဆိုက်တွင် /account-deletion စာမျက်နှာ ရှိသည်။ ငွေကြေးမှတ်တမ်းများကို မူရင်းကိုယ်ရေးအမှတ်အသား မပါဘဲ သိမ်းနိုင်သည်။ တရားဝင် သိမ်းဆည်းကာလကို အတည်မပြုမချင်း မဖော်ပြပါ။ ပုံမှန် အကောင့်ပြန်ဖွင့်ခြင်းဖြင့် ဖျက်သိမ်းမှုကို ပြန်မရနိုင်ပါ။\n\n'
      'ဆက်သွယ်ရန်။ အက်ပ်အတွင်း စကားပြောခန်း သို့မဟုတ် ဝင်ရောက်ကူညီမှု အဆက်အသွယ်များကို သုံးပါ။ ဤအက်ပ်တွင် သီးသန့် privacy အီးမေးလ် မသတ်မှတ်ထားပါ။';
}
