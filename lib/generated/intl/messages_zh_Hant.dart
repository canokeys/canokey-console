// DO NOT EDIT. This is code generated via package:intl/generate_localized.dart
// This is a library that provides messages for a zh_Hant locale. All the
// messages from the main program should be duplicated here with the same
// function name.

// Ignore issues from commonly used lints in this file.
// ignore_for_file:unnecessary_brace_in_string_interps, unnecessary_new
// ignore_for_file:prefer_single_quotes,comment_references, directives_ordering
// ignore_for_file:annotate_overrides,prefer_generic_function_type_aliases
// ignore_for_file:unused_import, file_names, avoid_escaping_inner_quotes
// ignore_for_file:unnecessary_string_interpolations, unnecessary_string_escapes

import 'package:intl/intl.dart';
import 'package:intl/message_lookup_by_library.dart';

final messages = new MessageLookup();

typedef String MessageIfAbsent(String messageStr, List<dynamic> args);

class MessageLookup extends MessageLookupByLibrary {
  String get localeName => 'zh_Hant';

  static String m0(applet) => "${applet} 已關閉，請先在設定中啟用。";

  static String m1(min, max) => "新 PIN 需要 ${min} 至 ${max} 個字元。";

  static String m2(items) => "將關閉以下存取方式：${items}。";

  static String m3(error) => "儲存失敗：${error}";

  static String m4(used, total) => "已使用 ${used} / ${total} 位元組";

  static String m5(error) => "無法儲存這筆記錄，請檢查填寫的內容。詳情：${error}";

  static String m6(protocol) => "${protocol} 企業版";

  static String m7(protocol) => "${protocol} 個人版";

  static String m8(name) =>
      "刪除 ${name} 後，CanoKey 將無法再為此帳戶產生驗證碼，且無法復原。請先確認您有其他驗證方式，或已在該服務中關閉兩步驟驗證。";

  static String m9(name) => "觸碰 CanoKey 時改為輸出 ${name} 的驗證碼？這會替換原來的觸碰輸出設定。";

  static String m10(keyType) => "修改 ${keyType} 金鑰的觸碰設定";

  static String m11(remaining) => "剩餘次數：${remaining}";

  static String m12(seconds) => "${seconds} 秒";

  static String m13(retries) => "PIN 輸入錯誤，剩餘重試次數：${retries}";

  static String m14(algorithm) => "演算法：${algorithm}";

  static String m15(slot) => "自我簽署憑證已寫入 ${slot} 槽位。";

  static String m16(min, max) => "新 PUK 需要 ${min} 至 ${max} 個字元。";

  static String m17(slot) => "清空槽位 ${slot}";

  static String m18(slot) => "刪除 ${slot} 槽位中的金鑰和憑證？此操作無法復原，請先確認您有其他登入或解密方式。";

  static String m19(algorithm) => "正在產生 ${algorithm} 金鑰";

  static String m20(length) => "密文檔案必須包含 ${length} 位元組。";

  static String m21(length) => "請選擇 ${length} 位元組的對方原始公鑰檔案。";

  static String m22(length) => "種子檔案必須包含 ${length} 位元組。";

  static String m23(slot) => "已為 ${slot} 槽位套用建議設定";

  static String m24(sourceSlot) => "移動 ${sourceSlot} 中的金鑰";

  static String m25(count) => "${count} 個已佔用";

  static String m26(action, slot) =>
      "${action} 將替換 ${slot} 槽位中的私密金鑰。依賴此金鑰的驗證或簽章可能會失效。";

  static String m27(policy) => "PIN：${policy}";

  static String m28(index) => "歷史金鑰 ${index}";

  static String m29(remaining, total) => "剩餘次數：${remaining}/${total}";

  static String m30(policy) => "觸碰：${policy}";

  static String m31(layout) => "目前：${layout}";

  static String m32(applet) => "重置後，${applet} 中的所有資料都將被刪除，無法復原。";

  static String m33(gesture) => "關閉${gesture}輸出";

  static String m34(gesture) => "取代${gesture}輸出";

  static String m35(gesture) => "觸碰輸出 · ${gesture}";

  static String m36(mode) => "將移除原來的${mode}設定，無法復原。";

  static String m37(min) => "至少 ${min} 個字元";

  static String m38(max) => "最多 ${max} 個字元";

  static String m39(length) => "需要 ${length} 個字元";

  static String m40(max) => "請輸入不大於 ${max} 的整數。";

  static String m41(min) => "請輸入不小於 ${min} 的整數。";

  static String m42(name) => "刪除 ${name} 的登入憑證？此操作無法復原，請先確認您有其他方式登入該服務。";

  static String m43(min) => "最短 PIN 長度只能調大、不能調小，且不得小於 ${min}。";

  static String m44(min) => "PIN 至少需要 ${min} 個字元，UTF-8 編碼後最多 63 位元組。";

  final messages = _notInlinedMessages(_notInlinedMessages);
  static Map<String, Function> _notInlinedMessages(_) => <String, Function>{
    "about": MessageLookupByLibrary.simpleMessage("關於"),
    "actions": MessageLookupByLibrary.simpleMessage("操作"),
    "add": MessageLookupByLibrary.simpleMessage("新增"),
    "adminPin": MessageLookupByLibrary.simpleMessage("管理 PIN"),
    "agreeAndContinue": MessageLookupByLibrary.simpleMessage("同意並繼續"),
    "androidAlertTitle": MessageLookupByLibrary.simpleMessage("讀取 CanoKey"),
    "androidPollCanoKeyPrompt": MessageLookupByLibrary.simpleMessage(
      "請用手機背面觸碰您的 CanoKey 或將其插入 USB 連接埠",
    ),
    "appDescription": MessageLookupByLibrary.simpleMessage(
      "CanoKey Console 是 CanoKey 開源安全金鑰的管理工具。",
    ),
    "appletDisabled": m0,
    "appletLocked": MessageLookupByLibrary.simpleMessage("該應用程式已被鎖定"),
    "applets": MessageLookupByLibrary.simpleMessage("應用程式"),
    "back": MessageLookupByLibrary.simpleMessage("上一步"),
    "beforeSourceLink": MessageLookupByLibrary.simpleMessage(
      "可在 GitHub 取得原始碼：",
    ),
    "browserNotSupported": MessageLookupByLibrary.simpleMessage(
      "此瀏覽器不支援 WebUSB。請使用支援 WebUSB 的瀏覽器或桌面版。",
    ),
    "buildCommit": MessageLookupByLibrary.simpleMessage("提交"),
    "buildTime": MessageLookupByLibrary.simpleMessage("建置時間"),
    "cancel": MessageLookupByLibrary.simpleMessage("取消"),
    "change": MessageLookupByLibrary.simpleMessage("修改"),
    "changePin": MessageLookupByLibrary.simpleMessage("修改 PIN"),
    "changePinPrompt": m1,
    "checkUsb": MessageLookupByLibrary.simpleMessage("確認 USB 連接穩固後重新讀取。"),
    "clearSearch": MessageLookupByLibrary.simpleMessage("清除搜尋"),
    "close": MessageLookupByLibrary.simpleMessage("關閉"),
    "collapseNav": MessageLookupByLibrary.simpleMessage("收合導覽"),
    "confirm": MessageLookupByLibrary.simpleMessage("確定"),
    "confirmDeleteCredential": MessageLookupByLibrary.simpleMessage("刪除憑證"),
    "confirmNewPin": MessageLookupByLibrary.simpleMessage("再次輸入新 PIN"),
    "connectFirst": MessageLookupByLibrary.simpleMessage("請先連線 CanoKey"),
    "copied": MessageLookupByLibrary.simpleMessage("已複製"),
    "copy": MessageLookupByLibrary.simpleMessage("複製"),
    "credentialSite": MessageLookupByLibrary.simpleMessage("網站 / RP ID"),
    "credentialUser": MessageLookupByLibrary.simpleMessage("使用者"),
    "delete": MessageLookupByLibrary.simpleMessage("刪除"),
    "deleteOtpAccount": MessageLookupByLibrary.simpleMessage("刪除 OTP 帳戶"),
    "deleted": MessageLookupByLibrary.simpleMessage("刪除成功"),
    "desktopPollCanoKeyPrompt": MessageLookupByLibrary.simpleMessage(
      "請將您的 CanoKey 插入 USB 連接埠",
    ),
    "desktopPollError": MessageLookupByLibrary.simpleMessage(
      "無法透過 USB 連接 CanoKey。請檢查裝置連線，然後重新開啟此應用程式。錯誤詳情：",
    ),
    "deviceAdminPin": MessageLookupByLibrary.simpleMessage("變更裝置管理員 PIN"),
    "deviceDetails": MessageLookupByLibrary.simpleMessage("裝置詳細資訊"),
    "deviceDevelopmentOnly": MessageLookupByLibrary.simpleMessage("僅供開發和診斷使用"),
    "deviceDisconnected": MessageLookupByLibrary.simpleMessage("CanoKey 已中斷連線"),
    "deviceSecurity": MessageLookupByLibrary.simpleMessage("裝置安全"),
    "deviceUnknownModel": MessageLookupByLibrary.simpleMessage("未識別型號"),
    "disable": MessageLookupByLibrary.simpleMessage("停用"),
    "disableInterfaces": m2,
    "disableSound": MessageLookupByLibrary.simpleMessage("無音效"),
    "disagreeAndExit": MessageLookupByLibrary.simpleMessage("不同意並結束"),
    "discardChanges": MessageLookupByLibrary.simpleMessage("放棄修改"),
    "enable": MessageLookupByLibrary.simpleMessage("啟用"),
    "enabled": MessageLookupByLibrary.simpleMessage("啟用"),
    "expandNav": MessageLookupByLibrary.simpleMessage("展開導覽"),
    "feedback": MessageLookupByLibrary.simpleMessage("意見回饋"),
    "fileSaveFailed": MessageLookupByLibrary.simpleMessage("儲存檔案失敗"),
    "fileSaveFailedWithError": m3,
    "fileSaved": MessageLookupByLibrary.simpleMessage("儲存成功"),
    "hideSecret": MessageLookupByLibrary.simpleMessage("隱藏金鑰"),
    "hmacKeyHint": MessageLookupByLibrary.simpleMessage(
      "輸入 40 位十六進位字元（20 位元組）。",
    ),
    "home": MessageLookupByLibrary.simpleMessage("首頁"),
    "homeAndroid": MessageLookupByLibrary.simpleMessage(
      "選取應用程式，透過 NFC 或 USB 讀取 CanoKey。",
    ),
    "homeDirectlySelect": MessageLookupByLibrary.simpleMessage("請選擇應用程式"),
    "homeIntro": MessageLookupByLibrary.simpleMessage(
      "開啟要用的應用程式，再依提示讀取 CanoKey。",
    ),
    "homeNfc": MessageLookupByLibrary.simpleMessage("選取應用程式後，依提示掃描 CanoKey。"),
    "homePreference": MessageLookupByLibrary.simpleMessage("可在設定中變更起始頁。"),
    "homePress": MessageLookupByLibrary.simpleMessage("點選"),
    "homeScreenTitle": MessageLookupByLibrary.simpleMessage("CanoKey Console"),
    "homeSelect": MessageLookupByLibrary.simpleMessage("選擇應用程式"),
    "homeShortcut": MessageLookupByLibrary.simpleMessage("想直接開啟常用應用程式？"),
    "homeUsb": MessageLookupByLibrary.simpleMessage(
      "透過 USB 連接 CanoKey，再選取應用程式讀取裝置。",
    ),
    "homeWelcome": MessageLookupByLibrary.simpleMessage("歡迎使用 CanoKey"),
    "interrupted": MessageLookupByLibrary.simpleMessage(
      "連線已中斷。請重新連接；使用 NFC 時，請讓 CanoKey 保持靠近手機。",
    ),
    "iosAlertMessage": MessageLookupByLibrary.simpleMessage(
      "使用 iPhone 頂部讀取 CanoKey",
    ),
    "iosPollCanoKeyPrompt": MessageLookupByLibrary.simpleMessage(
      "下拉頁面或點選「讀取裝置」，然後將 iPhone 頂部靠近 CanoKey，也可插入 USB 連接埠。",
    ),
    "iosReadingAlertMessage": MessageLookupByLibrary.simpleMessage(
      "正在讀卡，請勿移動卡片。",
    ),
    "iosRemoveCardMessage": MessageLookupByLibrary.simpleMessage("現在可以移開卡片了。"),
    "keepEditing": MessageLookupByLibrary.simpleMessage("繼續編輯"),
    "leaveDraft": MessageLookupByLibrary.simpleMessage(
      "修改尚未寫入 CanoKey，離開將遺失這些修改。",
    ),
    "logsClear": MessageLookupByLibrary.simpleMessage("清除日誌"),
    "logsClearPrompt": MessageLookupByLibrary.simpleMessage("清除本次執行的所有日誌？"),
    "logsCopied": MessageLookupByLibrary.simpleMessage("已複製記錄"),
    "logsCopyFailed": MessageLookupByLibrary.simpleMessage("無法複製記錄"),
    "logsEmpty": MessageLookupByLibrary.simpleMessage("本次執行尚無記錄"),
    "logsFull": MessageLookupByLibrary.simpleMessage("複製所有原始日誌"),
    "logsFullPrompt": MessageLookupByLibrary.simpleMessage(
      "原始日誌可能包含帳號和裝置識別碼。分享前請檢查內容。",
    ),
    "logsRecording": MessageLookupByLibrary.simpleMessage("啟用記錄"),
    "logsSafe": MessageLookupByLibrary.simpleMessage("複製去識別化日誌"),
    "logsSelection": MessageLookupByLibrary.simpleMessage("複製所選"),
    "logsTitle": MessageLookupByLibrary.simpleMessage("檢視記錄"),
    "missingDevice": MessageLookupByLibrary.simpleMessage("沒有看到裝置？"),
    "ndefAbsoluteUri": MessageLookupByLibrary.simpleMessage("絕對 URI"),
    "ndefAddRecord": MessageLookupByLibrary.simpleMessage("新增記錄"),
    "ndefAndroidApplication": MessageLookupByLibrary.simpleMessage(
      "Android 應用程式",
    ),
    "ndefAndroidPackage": MessageLookupByLibrary.simpleMessage("Android 套件名稱"),
    "ndefBluetoothAddressType": MessageLookupByLibrary.simpleMessage("位址類型"),
    "ndefBluetoothClassic": MessageLookupByLibrary.simpleMessage("經典藍牙"),
    "ndefBluetoothLowEnergy": MessageLookupByLibrary.simpleMessage("低功耗藍牙"),
    "ndefBluetoothPublicAddress": MessageLookupByLibrary.simpleMessage("公用位址"),
    "ndefBluetoothRandomAddress": MessageLookupByLibrary.simpleMessage("隨機位址"),
    "ndefBytesUsed": m4,
    "ndefCapacity": MessageLookupByLibrary.simpleMessage("容量"),
    "ndefCapacityExceeded": MessageLookupByLibrary.simpleMessage(
      "內容超出 NFC 標籤的容量，請減少內容後再試一次。",
    ),
    "ndefContact": MessageLookupByLibrary.simpleMessage("聯絡人"),
    "ndefContactEmail": MessageLookupByLibrary.simpleMessage("電子郵件（可選）"),
    "ndefContactName": MessageLookupByLibrary.simpleMessage("姓名"),
    "ndefContactOrganization": MessageLookupByLibrary.simpleMessage("組織（可選）"),
    "ndefCustom": MessageLookupByLibrary.simpleMessage("自訂記錄"),
    "ndefDeviceInformation": MessageLookupByLibrary.simpleMessage("裝置資訊"),
    "ndefDeviceModel": MessageLookupByLibrary.simpleMessage("型號"),
    "ndefDeviceName": MessageLookupByLibrary.simpleMessage("裝置名稱（可選）"),
    "ndefDeviceUniqueName": MessageLookupByLibrary.simpleMessage("唯一名稱（可選）"),
    "ndefDeviceVendor": MessageLookupByLibrary.simpleMessage("廠商"),
    "ndefDeviceVersion": MessageLookupByLibrary.simpleMessage("版本（可選）"),
    "ndefDiscardDraftDescription": MessageLookupByLibrary.simpleMessage(
      "重新整理並成功讀取標籤後，未儲存的修改將被捨棄。",
    ),
    "ndefEditRecord": MessageLookupByLibrary.simpleMessage("編輯記錄"),
    "ndefEncoding": MessageLookupByLibrary.simpleMessage("文字編碼"),
    "ndefExternal": MessageLookupByLibrary.simpleMessage("外部類型"),
    "ndefExternalType": MessageLookupByLibrary.simpleMessage("外部類型名稱"),
    "ndefHandover": MessageLookupByLibrary.simpleMessage("連線切換"),
    "ndefHandoverType": MessageLookupByLibrary.simpleMessage("切換記錄類型"),
    "ndefInvalidEmail": MessageLookupByLibrary.simpleMessage("請輸入有效的電子郵件位址。"),
    "ndefInvalidExternalType": MessageLookupByLibrary.simpleMessage(
      "請輸入小寫外部類型，例如 example.com:record。",
    ),
    "ndefInvalidLanguage": MessageLookupByLibrary.simpleMessage(
      "請輸入有效的語言代碼，例如 en 或 zh-Hans。",
    ),
    "ndefInvalidMacAddress": MessageLookupByLibrary.simpleMessage(
      "請輸入類似 AA:BB:CC:DD:EE:FF 的 MAC 位址。",
    ),
    "ndefInvalidMessage": MessageLookupByLibrary.simpleMessage(
      "無法讀取現有的 NFC 標籤內容。如需重新設定，請在設定中重置 NFC Tag；這會刪除原有的標籤內容。",
    ),
    "ndefInvalidMimeType": MessageLookupByLibrary.simpleMessage(
      "請輸入有效的 MIME 類型，例如 text/plain。",
    ),
    "ndefInvalidPackageName": MessageLookupByLibrary.simpleMessage(
      "請輸入有效的 Android 套件名稱，例如 com.example.app。",
    ),
    "ndefInvalidPhoneNumber": MessageLookupByLibrary.simpleMessage(
      "請輸入有效的電話號碼。",
    ),
    "ndefInvalidRecord": m5,
    "ndefInvalidUri": MessageLookupByLibrary.simpleMessage(
      "請輸入完整的連結，例如 https://example.com 或 mailto:name@example.com。",
    ),
    "ndefInvalidUuid": MessageLookupByLibrary.simpleMessage("請輸入標準格式的 UUID。"),
    "ndefLanguage": MessageLookupByLibrary.simpleMessage("語言代碼"),
    "ndefMacAddress": MessageLookupByLibrary.simpleMessage("MAC 位址"),
    "ndefMime": MessageLookupByLibrary.simpleMessage("MIME"),
    "ndefMimeType": MessageLookupByLibrary.simpleMessage("MIME 類型"),
    "ndefMoveDown": MessageLookupByLibrary.simpleMessage("下移"),
    "ndefMoveUp": MessageLookupByLibrary.simpleMessage("上移"),
    "ndefNoRecords": MessageLookupByLibrary.simpleMessage("尚無記錄"),
    "ndefNoRecordsDescription": MessageLookupByLibrary.simpleMessage(
      "新增連結、文字或其他內容，供其他裝置透過 NFC 讀取。",
    ),
    "ndefOptionalHex": MessageLookupByLibrary.simpleMessage("十六進位內容，可留空"),
    "ndefOther": MessageLookupByLibrary.simpleMessage("其他"),
    "ndefPayload": MessageLookupByLibrary.simpleMessage("記錄內容"),
    "ndefPayloadConversionFailed": MessageLookupByLibrary.simpleMessage(
      "無法轉換內容編碼。請檢查十六進位格式，或確認內容是有效的 UTF-8 文字。",
    ),
    "ndefPayloadEncoding": MessageLookupByLibrary.simpleMessage("內容編碼"),
    "ndefPayloadHex": MessageLookupByLibrary.simpleMessage("十六進位"),
    "ndefPayloadText": MessageLookupByLibrary.simpleMessage("文字"),
    "ndefPhone": MessageLookupByLibrary.simpleMessage("電話"),
    "ndefPhoneNumber": MessageLookupByLibrary.simpleMessage("電話號碼"),
    "ndefReadOnly": MessageLookupByLibrary.simpleMessage("NFC 標籤目前為唯讀。"),
    "ndefReadOnlyDescription": MessageLookupByLibrary.simpleMessage(
      "NFC 標籤為唯讀，無法寫入。",
    ),
    "ndefReadOnlyStatus": MessageLookupByLibrary.simpleMessage("唯讀"),
    "ndefRecordId": MessageLookupByLibrary.simpleMessage("記錄 ID（可選，十六進位）"),
    "ndefRecordType": MessageLookupByLibrary.simpleMessage("記錄類型"),
    "ndefRecords": MessageLookupByLibrary.simpleMessage("記錄"),
    "ndefRequiredField": MessageLookupByLibrary.simpleMessage("請填寫此項。"),
    "ndefSaveToKey": MessageLookupByLibrary.simpleMessage("儲存到 CanoKey"),
    "ndefSaved": MessageLookupByLibrary.simpleMessage("NFC 標籤記錄已儲存"),
    "ndefSignature": MessageLookupByLibrary.simpleMessage("簽章"),
    "ndefSmartPoster": MessageLookupByLibrary.simpleMessage("智慧海報"),
    "ndefSmartPosterAction": MessageLookupByLibrary.simpleMessage("建議操作"),
    "ndefSmartPosterActionEdit": MessageLookupByLibrary.simpleMessage("編輯"),
    "ndefSmartPosterActionOpen": MessageLookupByLibrary.simpleMessage("開啟"),
    "ndefSmartPosterActionSave": MessageLookupByLibrary.simpleMessage("儲存"),
    "ndefSmartPosterTitle": MessageLookupByLibrary.simpleMessage("標題（可選）"),
    "ndefSynced": MessageLookupByLibrary.simpleMessage("與上次讀取或寫入的內容一致"),
    "ndefTagContent": MessageLookupByLibrary.simpleMessage("NFC 標籤內容"),
    "ndefTagContentDescription": MessageLookupByLibrary.simpleMessage(
      "設定其他裝置透過 NFC 讀取 CanoKey 時取得的內容。",
    ),
    "ndefText": MessageLookupByLibrary.simpleMessage("文字"),
    "ndefTextValue": MessageLookupByLibrary.simpleMessage("文字內容"),
    "ndefTnfAbsoluteUri": MessageLookupByLibrary.simpleMessage("絕對 URI"),
    "ndefTnfEmpty": MessageLookupByLibrary.simpleMessage("空記錄"),
    "ndefTnfExternal": MessageLookupByLibrary.simpleMessage("NFC Forum 外部類型"),
    "ndefTnfMedia": MessageLookupByLibrary.simpleMessage("媒體類型 (MIME)"),
    "ndefTnfRequiresEmptyType": MessageLookupByLibrary.simpleMessage(
      "所選記錄格式不允許填寫類型名稱，請清空該欄位。",
    ),
    "ndefTnfUnchanged": MessageLookupByLibrary.simpleMessage("沿用上一段的類型"),
    "ndefTnfUnknown": MessageLookupByLibrary.simpleMessage("未知類型"),
    "ndefTnfWellKnown": MessageLookupByLibrary.simpleMessage("NFC Forum 已知類型"),
    "ndefTypeName": MessageLookupByLibrary.simpleMessage("類型名稱"),
    "ndefTypeNameFormat": MessageLookupByLibrary.simpleMessage("類型名稱格式（TNF）"),
    "ndefUnsavedChanges": MessageLookupByLibrary.simpleMessage("有尚未儲存的修改"),
    "ndefUri": MessageLookupByLibrary.simpleMessage("連結"),
    "ndefUriValue": MessageLookupByLibrary.simpleMessage("連結網址"),
    "ndefWifi": MessageLookupByLibrary.simpleMessage("Wi-Fi"),
    "ndefWifiAuthentication": MessageLookupByLibrary.simpleMessage("驗證方式"),
    "ndefWifiEncryption": MessageLookupByLibrary.simpleMessage("加密方式"),
    "ndefWifiEnterprise": m6,
    "ndefWifiNoEncryption": MessageLookupByLibrary.simpleMessage("不加密"),
    "ndefWifiOpen": MessageLookupByLibrary.simpleMessage("開放網路"),
    "ndefWifiPassword": MessageLookupByLibrary.simpleMessage("網路密碼"),
    "ndefWifiPersonal": m7,
    "ndefWifiShared": MessageLookupByLibrary.simpleMessage("共用金鑰"),
    "ndefWritable": MessageLookupByLibrary.simpleMessage("可寫"),
    "ndefWriting": MessageLookupByLibrary.simpleMessage("正在寫入 CanoKey…"),
    "networkError": MessageLookupByLibrary.simpleMessage(
      "與 CanoKey 通訊失敗，請重新連接後再試一次。",
    ),
    "newPin": MessageLookupByLibrary.simpleMessage("新 PIN"),
    "next": MessageLookupByLibrary.simpleMessage("下一步"),
    "nfcReadingTitle": MessageLookupByLibrary.simpleMessage("正在讀取 CanoKey"),
    "nfcSound": MessageLookupByLibrary.simpleMessage("NFC 互動音效"),
    "nfcSoundPrompt": MessageLookupByLibrary.simpleMessage(
      "播放順序：讀卡開始、讀卡結束、讀卡失敗",
    ),
    "nfcWaitingMessage": MessageLookupByLibrary.simpleMessage(
      "請將 CanoKey 靠近手機背面的 NFC 感應區域。",
    ),
    "noCard": MessageLookupByLibrary.simpleMessage("未找到 CanoKey"),
    "noCredential": MessageLookupByLibrary.simpleMessage("沒有可列出的憑證"),
    "noMatchingCredential": MessageLookupByLibrary.simpleMessage("沒有找到相符的憑證"),
    "notSupported": MessageLookupByLibrary.simpleMessage("不支援該操作"),
    "notSupportedInNFC": MessageLookupByLibrary.simpleMessage(
      "此操作需要透過 USB 連接 CanoKey。",
    ),
    "oathAccount": MessageLookupByLibrary.simpleMessage("帳戶"),
    "oathAddAccount": MessageLookupByLibrary.simpleMessage("新增帳戶"),
    "oathAddByScanning": MessageLookupByLibrary.simpleMessage("掃描 QR Code 新增"),
    "oathAddByScreen": MessageLookupByLibrary.simpleMessage("掃描螢幕上的 QR Code"),
    "oathAddManually": MessageLookupByLibrary.simpleMessage("手動新增"),
    "oathAdded": MessageLookupByLibrary.simpleMessage("新增成功"),
    "oathAdvancedSettings": MessageLookupByLibrary.simpleMessage(
      "請使用服務商提供的參數，否則產生的驗證碼可能無法使用。",
    ),
    "oathAlgorithm": MessageLookupByLibrary.simpleMessage("演算法"),
    "oathCode": MessageLookupByLibrary.simpleMessage("密碼"),
    "oathCodeChanged": MessageLookupByLibrary.simpleMessage("密碼已修改"),
    "oathCopy": MessageLookupByLibrary.simpleMessage("複製"),
    "oathCounter": MessageLookupByLibrary.simpleMessage("計數器初始值"),
    "oathCounterMustBeNumber": MessageLookupByLibrary.simpleMessage("請輸入整數"),
    "oathDelete": m8,
    "oathDescription": MessageLookupByLibrary.simpleMessage(
      "管理帳戶的一次性驗證碼（TOTP / HOTP）。",
    ),
    "oathDigits": MessageLookupByLibrary.simpleMessage("位數"),
    "oathDuplicated": MessageLookupByLibrary.simpleMessage("帳戶已存在"),
    "oathInputCode": MessageLookupByLibrary.simpleMessage("解鎖 CanoKey"),
    "oathInputCodePrompt": MessageLookupByLibrary.simpleMessage(
      "該 CanoKey 受密碼保護，請輸入密碼。",
    ),
    "oathInvalidKey": MessageLookupByLibrary.simpleMessage("金鑰無效"),
    "oathIssuer": MessageLookupByLibrary.simpleMessage("服務商"),
    "oathNewCode": MessageLookupByLibrary.simpleMessage("新密碼"),
    "oathNewCodePrompt": MessageLookupByLibrary.simpleMessage(
      "輸入新密碼。留空並儲存可取消密碼保護。",
    ),
    "oathNoQr": MessageLookupByLibrary.simpleMessage("未偵測到 QR Code"),
    "oathPeriod": MessageLookupByLibrary.simpleMessage("更新間隔（秒）"),
    "oathRequireTouch": MessageLookupByLibrary.simpleMessage("需要觸碰"),
    "oathRequired": MessageLookupByLibrary.simpleMessage("請填寫此項"),
    "oathSearch": MessageLookupByLibrary.simpleMessage("搜尋帳戶名稱或電子郵件"),
    "oathSecret": MessageLookupByLibrary.simpleMessage("金鑰"),
    "oathSetCode": MessageLookupByLibrary.simpleMessage("設定密碼"),
    "oathSetDefault": MessageLookupByLibrary.simpleMessage("設為觸碰輸出"),
    "oathSetDefaultPrompt": m9,
    "oathSlot": MessageLookupByLibrary.simpleMessage("密碼槽位"),
    "oathTooLong": MessageLookupByLibrary.simpleMessage(
      "發行方和帳戶名稱連同冒號最多為 64 個 UTF-8 位元組。",
    ),
    "oathType": MessageLookupByLibrary.simpleMessage("類型"),
    "off": MessageLookupByLibrary.simpleMessage("關"),
    "oldPin": MessageLookupByLibrary.simpleMessage("目前 PIN"),
    "on": MessageLookupByLibrary.simpleMessage("開"),
    "openpgpAdminPin": MessageLookupByLibrary.simpleMessage("管理員 PIN"),
    "openpgpAdminPinLength": MessageLookupByLibrary.simpleMessage(
      "管理員 PIN 長度必須為 8 到 64 個字元。",
    ),
    "openpgpAuthentication": MessageLookupByLibrary.simpleMessage("驗證"),
    "openpgpCacheSeconds": MessageLookupByLibrary.simpleMessage("有效時間（秒）"),
    "openpgpCardHolder": MessageLookupByLibrary.simpleMessage("持卡人"),
    "openpgpCardInfo": MessageLookupByLibrary.simpleMessage("卡片資訊"),
    "openpgpChangeAdminPin": MessageLookupByLibrary.simpleMessage("修改 管理員 PIN"),
    "openpgpChangeInteraction": m10,
    "openpgpChangeSignaturePinPolicy": MessageLookupByLibrary.simpleMessage(
      "修改簽章 PIN 策略",
    ),
    "openpgpChangeTouchCacheTime": MessageLookupByLibrary.simpleMessage(
      "修改觸碰確認有效時間",
    ),
    "openpgpCurrentAdminPin": MessageLookupByLibrary.simpleMessage(
      "目前 管理員 PIN",
    ),
    "openpgpDescription": MessageLookupByLibrary.simpleMessage(
      "查看 OpenPGP 卡片資訊，管理 PIN 和觸碰確認方式。",
    ),
    "openpgpEncryption": MessageLookupByLibrary.simpleMessage("加密"),
    "openpgpKeyEmpty": MessageLookupByLibrary.simpleMessage("空"),
    "openpgpKeyImported": MessageLookupByLibrary.simpleMessage("已匯入"),
    "openpgpKeyNone": MessageLookupByLibrary.simpleMessage("未設定"),
    "openpgpKeys": MessageLookupByLibrary.simpleMessage("金鑰資訊"),
    "openpgpManufacturer": MessageLookupByLibrary.simpleMessage("製造商"),
    "openpgpNewAdminPin": MessageLookupByLibrary.simpleMessage("新 管理員 PIN"),
    "openpgpPermanentTouchConfirmation": MessageLookupByLibrary.simpleMessage(
      "我確認永久啟用後，此金鑰的觸碰策略無法再關閉。",
    ),
    "openpgpPubkeyUrl": MessageLookupByLibrary.simpleMessage("公開金鑰網址"),
    "openpgpResetCode": MessageLookupByLibrary.simpleMessage("重設碼"),
    "openpgpRetries": m11,
    "openpgpRetriesUnknown": MessageLookupByLibrary.simpleMessage("剩餘次數：未知"),
    "openpgpSN": MessageLookupByLibrary.simpleMessage("序號"),
    "openpgpSetPinRetries": MessageLookupByLibrary.simpleMessage("設定 PIN 重試次數"),
    "openpgpSetPinRetriesPrompt": MessageLookupByLibrary.simpleMessage(
      "此操作會將 使用者 PIN 重置為 123456，管理員 PIN 重置為 12345678。",
    ),
    "openpgpSetPinRetriesTitle": MessageLookupByLibrary.simpleMessage(
      "設定 PIN 和重設碼的重試次數",
    ),
    "openpgpSetResetCode": MessageLookupByLibrary.simpleMessage("設定 重設碼"),
    "openpgpSetResetCodePrompt": MessageLookupByLibrary.simpleMessage(
      "重設碼 長度必須為 8 到 64 個字元，需要 管理員 PIN 授權。",
    ),
    "openpgpSetTouchCacheTime": MessageLookupByLibrary.simpleMessage(
      "設定觸碰確認有效時間",
    ),
    "openpgpSetTouchCacheTimePrompt": MessageLookupByLibrary.simpleMessage(
      "設定觸碰一次後多久內不需再次觸碰。設為 0 表示每次操作都需觸碰。修改需要驗證管理員 PIN。",
    ),
    "openpgpSignature": MessageLookupByLibrary.simpleMessage("簽章"),
    "openpgpSignaturePin": MessageLookupByLibrary.simpleMessage("簽章 PIN"),
    "openpgpSignaturePinPolicy": MessageLookupByLibrary.simpleMessage(
      "簽章 PIN 策略",
    ),
    "openpgpTouchCacheOff": MessageLookupByLibrary.simpleMessage("0 秒（每次觸碰）"),
    "openpgpTouchCacheSeconds": m12,
    "openpgpTouchCached": MessageLookupByLibrary.simpleMessage("限時免觸碰"),
    "openpgpTouchCachedLabel": MessageLookupByLibrary.simpleMessage("觸碰：限時免確認"),
    "openpgpTouchNone": MessageLookupByLibrary.simpleMessage("無需觸碰"),
    "openpgpTouchOffLabel": MessageLookupByLibrary.simpleMessage("觸碰：關閉"),
    "openpgpTouchOnLabel": MessageLookupByLibrary.simpleMessage("觸碰：開啟"),
    "openpgpTouchPermanent": MessageLookupByLibrary.simpleMessage("需要觸碰（不可關閉）"),
    "openpgpTouchPermanentCached": MessageLookupByLibrary.simpleMessage(
      "限時免觸碰（不可關閉）",
    ),
    "openpgpTouchPermanentCachedLabel": MessageLookupByLibrary.simpleMessage(
      "觸碰：限時免確認，不可關閉",
    ),
    "openpgpTouchPermanentLabel": MessageLookupByLibrary.simpleMessage(
      "觸碰：需要，不可關閉",
    ),
    "openpgpTouchRequired": MessageLookupByLibrary.simpleMessage("需要觸碰"),
    "openpgpUIF": MessageLookupByLibrary.simpleMessage("觸碰設定"),
    "openpgpUifCacheTime": MessageLookupByLibrary.simpleMessage("觸碰確認有效時間"),
    "openpgpUifCacheTimeChanged": MessageLookupByLibrary.simpleMessage(
      "觸碰確認有效時間已修改",
    ),
    "openpgpUifChanged": MessageLookupByLibrary.simpleMessage("觸碰設定修改成功"),
    "openpgpUifOff": MessageLookupByLibrary.simpleMessage("關閉"),
    "openpgpUifOn": MessageLookupByLibrary.simpleMessage("開啟"),
    "openpgpUifPermanent": MessageLookupByLibrary.simpleMessage("永久啟用（無法再關閉）"),
    "openpgpUnblockUserPin": MessageLookupByLibrary.simpleMessage("解鎖 使用者 PIN"),
    "openpgpUseAdminPin": MessageLookupByLibrary.simpleMessage("使用 管理員 PIN"),
    "openpgpUseResetCode": MessageLookupByLibrary.simpleMessage("使用 重設碼"),
    "openpgpUserPin": MessageLookupByLibrary.simpleMessage("使用者 PIN"),
    "openpgpUserPinLength": MessageLookupByLibrary.simpleMessage(
      "使用者 PIN 長度必須為 6 到 64 個字元。",
    ),
    "openpgpVerifyEverySignature": MessageLookupByLibrary.simpleMessage(
      "每次簽章都驗證",
    ),
    "openpgpVerifyEverySignaturePrompt": MessageLookupByLibrary.simpleMessage(
      "每次簽章都驗證 使用者 PIN",
    ),
    "openpgpVerifyOnceAfterInsertion": MessageLookupByLibrary.simpleMessage(
      "插入後驗證一次",
    ),
    "openpgpVerifyOnceAfterInsertionPrompt":
        MessageLookupByLibrary.simpleMessage("每次插入後只驗證一次"),
    "openpgpVersion": MessageLookupByLibrary.simpleMessage("版本"),
    "operationFailed": MessageLookupByLibrary.simpleMessage(
      "操作失敗，請重新讀取 CanoKey 後再試一次。",
    ),
    "operationSavedRefreshFailed": MessageLookupByLibrary.simpleMessage(
      "修改已儲存，但無法重新整理狀態。請重新讀取 CanoKey。",
    ),
    "orderCard": MessageLookupByLibrary.simpleMessage("預設順序"),
    "orderName": MessageLookupByLibrary.simpleMessage("依名稱排序"),
    "other": MessageLookupByLibrary.simpleMessage("其他"),
    "otpEmpty": MessageLookupByLibrary.simpleMessage("尚未新增 OTP 帳戶"),
    "otpNext": MessageLookupByLibrary.simpleMessage("產生新碼"),
    "otpNoResults": MessageLookupByLibrary.simpleMessage("沒有符合的帳戶"),
    "otpRead": MessageLookupByLibrary.simpleMessage("重新讀卡取碼"),
    "otpTitle": MessageLookupByLibrary.simpleMessage("一次性密碼"),
    "otpTouch": MessageLookupByLibrary.simpleMessage("觸碰取得"),
    "otpTouchPending": MessageLookupByLibrary.simpleMessage("等待觸碰…"),
    "otpValue": MessageLookupByLibrary.simpleMessage("驗證碼"),
    "passConfigured": MessageLookupByLibrary.simpleMessage("已設定"),
    "passDescription": MessageLookupByLibrary.simpleMessage(
      "設定短按或長按 CanoKey 時輸出的密碼。",
    ),
    "passInputPinPrompt": MessageLookupByLibrary.simpleMessage(
      "請輸入設定頁面使用的管理 PIN，預設值為 123456。",
    ),
    "passNotSupported": MessageLookupByLibrary.simpleMessage(
      "您的 CanoKey 不支援 Pass 功能。",
    ),
    "passSlotConfigPrompt": MessageLookupByLibrary.simpleMessage(
      "選擇觸碰 CanoKey 時執行的操作。如需輸出 HOTP 驗證碼，請在 OTP 頁面設定。",
    ),
    "passSlotConfigTitle": MessageLookupByLibrary.simpleMessage("觸碰輸出設定"),
    "passSlotHmacSha1": MessageLookupByLibrary.simpleMessage("HMAC-SHA1"),
    "passSlotHmacSha1Key": MessageLookupByLibrary.simpleMessage(
      "20 位元組 HMAC-SHA1 金鑰（十六進位）",
    ),
    "passSlotHotp": MessageLookupByLibrary.simpleMessage("HOTP"),
    "passSlotLong": MessageLookupByLibrary.simpleMessage("長按"),
    "passSlotOff": MessageLookupByLibrary.simpleMessage("關閉"),
    "passSlotShort": MessageLookupByLibrary.simpleMessage("短按"),
    "passSlotStatic": MessageLookupByLibrary.simpleMessage("固定密碼"),
    "passSlotUnknown": MessageLookupByLibrary.simpleMessage("未知"),
    "passSlotWithEnter": MessageLookupByLibrary.simpleMessage("輸出後按 Enter"),
    "passStatus": MessageLookupByLibrary.simpleMessage("狀態"),
    "passUnconfigured": MessageLookupByLibrary.simpleMessage("尚未設定"),
    "passkey": MessageLookupByLibrary.simpleMessage("通行密鑰"),
    "pgpNewLimit": MessageLookupByLibrary.simpleMessage("新上限（1–15）"),
    "pgpNoRecovery": MessageLookupByLibrary.simpleMessage(
      "管理員 PIN 和重設碼均無可用次數，無法解除使用者 PIN 鎖定。",
    ),
    "pgpResetLimits": MessageLookupByLibrary.simpleMessage("重設 PIN 並設定次數"),
    "pgpUserLocked": MessageLookupByLibrary.simpleMessage("使用者 PIN 已鎖定"),
    "pinChanged": MessageLookupByLibrary.simpleMessage("PIN 修改成功"),
    "pinConfirmationMismatch": MessageLookupByLibrary.simpleMessage(
      "兩次輸入的 PIN 不一致",
    ),
    "pinIncorrect": MessageLookupByLibrary.simpleMessage("PIN 輸入錯誤"),
    "pinInvalidLength": MessageLookupByLibrary.simpleMessage("長度錯誤"),
    "pinLength": MessageLookupByLibrary.simpleMessage("輸入的 PIN 長度錯誤"),
    "pinRetries": m13,
    "pinVerificationFailed": MessageLookupByLibrary.simpleMessage(
      "PIN 驗證失敗，請重新讀取 CanoKey 後再試一次。",
    ),
    "pivActionsDescription": MessageLookupByLibrary.simpleMessage(
      "選擇此槽位要執行的操作。",
    ),
    "pivAdd": MessageLookupByLibrary.simpleMessage("建立"),
    "pivAdmin": MessageLookupByLibrary.simpleMessage("PIV 管理"),
    "pivAdvanced": MessageLookupByLibrary.simpleMessage("PIV 進階設定"),
    "pivAgreeGroup": MessageLookupByLibrary.simpleMessage("金鑰協議"),
    "pivAgreementHint": MessageLookupByLibrary.simpleMessage(
      "與對方協議共用金鑰。不能簽章或產生 CSR。",
    ),
    "pivAlgorithm": MessageLookupByLibrary.simpleMessage("金鑰演算法"),
    "pivAlgorithmColumn": MessageLookupByLibrary.simpleMessage("演算法"),
    "pivAlgorithmIds": MessageLookupByLibrary.simpleMessage("演算法 ID"),
    "pivAlgorithmIdsPrompt": MessageLookupByLibrary.simpleMessage(
      "允許 CanoKey 使用擴充演算法。",
    ),
    "pivAlgorithmIdsTitle": MessageLookupByLibrary.simpleMessage("PIV 演算法 ID"),
    "pivAlgorithmIdsUpdateFailed": MessageLookupByLibrary.simpleMessage(
      "更新 PIV 演算法 ID 失敗",
    ),
    "pivAlgorithmIdsWarning": MessageLookupByLibrary.simpleMessage(
      "通常不需修改。只有軟體或韌體要求使用其他演算法 ID 時才需要變更。填錯後，現有金鑰可能無法辨識；恢復正確的 ID 後可重新辨識。",
    ),
    "pivAlgorithmValue": m14,
    "pivAllRetired": MessageLookupByLibrary.simpleMessage("查看全部歷史插槽"),
    "pivAttestationUnavailable": MessageLookupByLibrary.simpleMessage(
      "無法產生證明憑證。裝置必須已設定 F9 證明金鑰和憑證。",
    ),
    "pivAuthentication": MessageLookupByLibrary.simpleMessage(
      "驗證（Authentication）",
    ),
    "pivBasicConstraints": MessageLookupByLibrary.simpleMessage("憑證基本限制"),
    "pivCardAuthentication": MessageLookupByLibrary.simpleMessage(
      "卡驗證（Card Authentication）",
    ),
    "pivCertPending": MessageLookupByLibrary.simpleMessage(
      "私鑰已寫入，憑證寫入結果待確認。請先核對槽位。",
    ),
    "pivCertificate": MessageLookupByLibrary.simpleMessage("憑證"),
    "pivCertificateCopied": MessageLookupByLibrary.simpleMessage("憑證已複製"),
    "pivCertificateCreated": MessageLookupByLibrary.simpleMessage("憑證已建立"),
    "pivCertificateCustom": MessageLookupByLibrary.simpleMessage("自訂設定"),
    "pivCertificateDoesNotMatchPrivateKey":
        MessageLookupByLibrary.simpleMessage("憑證公開金鑰與所選私密金鑰不相符。"),
    "pivCertificateExportOnly": MessageLookupByLibrary.simpleMessage(
      "ML-DSA-87 自簽憑證超過了槽位容量，只能匯出為 PEM。槽位內原有的憑證會保留。",
    ),
    "pivCertificateExtensions": MessageLookupByLibrary.simpleMessage("憑證擴充欄位"),
    "pivCertificateInfo": MessageLookupByLibrary.simpleMessage("憑證資訊"),
    "pivCertificateInfoDescription": MessageLookupByLibrary.simpleMessage(
      "目前槽位中的憑證詳細資訊。",
    ),
    "pivCertificateIssuer": MessageLookupByLibrary.simpleMessage("簽發者"),
    "pivCertificateKey": MessageLookupByLibrary.simpleMessage("憑證公開金鑰"),
    "pivCertificateMatchesPrivateKey": MessageLookupByLibrary.simpleMessage(
      "憑證與私密金鑰相符",
    ),
    "pivCertificateMismatchPrivateKey": MessageLookupByLibrary.simpleMessage(
      "憑證與私密金鑰不相符",
    ),
    "pivCertificateOnlyKeepsPrivateKey": MessageLookupByLibrary.simpleMessage(
      "只匯入憑證不會改變私密金鑰。請確認該憑證屬於卡內已有私密金鑰。",
    ),
    "pivCertificatePending": MessageLookupByLibrary.simpleMessage(
      "開啟插槽查看憑證詳細資料。",
    ),
    "pivCertificatePresent": MessageLookupByLibrary.simpleMessage("已存有憑證"),
    "pivCertificateSerial": MessageLookupByLibrary.simpleMessage("序號"),
    "pivCertificateSize": MessageLookupByLibrary.simpleMessage("憑證大小"),
    "pivCertificateStatus": MessageLookupByLibrary.simpleMessage("憑證狀態"),
    "pivCertificateSubject": MessageLookupByLibrary.simpleMessage("憑證主體"),
    "pivCertificateSubjectAndExtensions": MessageLookupByLibrary.simpleMessage(
      "憑證資訊與擴充欄位",
    ),
    "pivCertificateSubjectStep": MessageLookupByLibrary.simpleMessage("憑證主體資訊"),
    "pivCertificateTooLarge": MessageLookupByLibrary.simpleMessage(
      "憑證超過了卡內槽位的容量。",
    ),
    "pivCertificateValidFrom": MessageLookupByLibrary.simpleMessage("生效時間"),
    "pivCertificateValidTo": MessageLookupByLibrary.simpleMessage("失效時間"),
    "pivCertificateWritten": m15,
    "pivChangeManagementKey": MessageLookupByLibrary.simpleMessage("修改管理金鑰"),
    "pivChangeManagementKeyPrompt": MessageLookupByLibrary.simpleMessage(
      "新管理金鑰的長度應當為 24 位元組。請妥善保管管理金鑰，否則您將無法管理 PIV 應用程式。",
    ),
    "pivChangePUK": MessageLookupByLibrary.simpleMessage("修改 PUK"),
    "pivChangePUKPrompt": m16,
    "pivChanged": MessageLookupByLibrary.simpleMessage("已變更"),
    "pivCheckAgain": MessageLookupByLibrary.simpleMessage("重新核對原卡"),
    "pivClearSlot": MessageLookupByLibrary.simpleMessage("清空槽位"),
    "pivClearSlotFailed": MessageLookupByLibrary.simpleMessage(
      "清空槽位失敗。請確認韌體支援刪除私密金鑰。",
    ),
    "pivClearSlotPrompt": MessageLookupByLibrary.simpleMessage(
      "此操作會刪除此槽位中的私密金鑰和憑證。請確認您仍有其他驗證方式。",
    ),
    "pivClearSlotTitle": m17,
    "pivCommonName": MessageLookupByLibrary.simpleMessage("一般名稱（CN）"),
    "pivCompared": MessageLookupByLibrary.simpleMessage("與上次讀卡比較"),
    "pivContinueManagementKeyChange": MessageLookupByLibrary.simpleMessage(
      "繼續",
    ),
    "pivCopyPem": MessageLookupByLibrary.simpleMessage("複製 PEM"),
    "pivCountryCode": MessageLookupByLibrary.simpleMessage("國家或地區代碼"),
    "pivCreateCertificate": MessageLookupByLibrary.simpleMessage("建立憑證"),
    "pivCreateCertificateFailed": MessageLookupByLibrary.simpleMessage(
      "建立憑證失敗",
    ),
    "pivCreateReplace": MessageLookupByLibrary.simpleMessage("產生金鑰並替換憑證"),
    "pivCreatingSelfSignedCertificate": MessageLookupByLibrary.simpleMessage(
      "建立自我簽署憑證",
    ),
    "pivCredentials": MessageLookupByLibrary.simpleMessage("PIN 與復原"),
    "pivCsrCopied": MessageLookupByLibrary.simpleMessage("CSR 已複製"),
    "pivCsrGenerated": MessageLookupByLibrary.simpleMessage("CSR 已產生"),
    "pivCsrGenerationPrompt": MessageLookupByLibrary.simpleMessage(
      "產生憑證簽署請求（CSR），用於向憑證授權單位申請憑證。新金鑰將在 CanoKey 中產生。",
    ),
    "pivCsrHint": MessageLookupByLibrary.simpleMessage("產生憑證簽署要求，提交給憑證授權單位。"),
    "pivCsrSubject": MessageLookupByLibrary.simpleMessage("憑證請求資訊"),
    "pivDangerDescription": MessageLookupByLibrary.simpleMessage(
      "移動或刪除金鑰前，請確認您有其他登入或解密方式。",
    ),
    "pivDangerZone": MessageLookupByLibrary.simpleMessage("危險操作"),
    "pivDataRefreshIncomplete": MessageLookupByLibrary.simpleMessage(
      "狀態未能完整重新整理，目前顯示上次讀取的資料；可重新讀卡更新。",
    ),
    "pivDecapsulateFile": MessageLookupByLibrary.simpleMessage("解封裝密文檔案"),
    "pivDelete": MessageLookupByLibrary.simpleMessage("刪除"),
    "pivDeleteSlot": m18,
    "pivDeriveSecret": MessageLookupByLibrary.simpleMessage("用對方公鑰協議金鑰"),
    "pivDestinationSlot": MessageLookupByLibrary.simpleMessage("目標槽位"),
    "pivDiagnostics": MessageLookupByLibrary.simpleMessage("金鑰操作"),
    "pivDisablePinProtectedManagementKey": MessageLookupByLibrary.simpleMessage(
      "改為手動管理金鑰",
    ),
    "pivDisablePinProtectedManagementKeyFailed":
        MessageLookupByLibrary.simpleMessage("改為手動管理金鑰失敗"),
    "pivDisablePinProtectedManagementKeyPrompt":
        MessageLookupByLibrary.simpleMessage(
          "將設定新的管理金鑰，並刪除 CanoKey 中由 PIN 保護的副本。之後需要手動輸入管理金鑰。PUK 仍會鎖定；如需恢復 PUK，可在退出此模式後重設重試次數，但這也會重置 PIN。",
        ),
    "pivDisablePinProtectedManagementKeySuccess":
        MessageLookupByLibrary.simpleMessage("之後需要手動輸入管理金鑰"),
    "pivDnsSans": MessageLookupByLibrary.simpleMessage("網域名稱（多個名稱以逗號分隔）"),
    "pivDoneRefresh": MessageLookupByLibrary.simpleMessage(
      "寫入已完成，清單待更新。請重新讀卡。",
    ),
    "pivDownloadAttestation": MessageLookupByLibrary.simpleMessage("下載證明憑證"),
    "pivEmpty": MessageLookupByLibrary.simpleMessage("空"),
    "pivEnablePinProtectedManagementKey": MessageLookupByLibrary.simpleMessage(
      "使用 PIN 保護管理金鑰",
    ),
    "pivEnablePinProtectedManagementKeyFailed":
        MessageLookupByLibrary.simpleMessage("儲存 PIN 保護管理金鑰失敗"),
    "pivEnablePinProtectedManagementKeyPrompt":
        MessageLookupByLibrary.simpleMessage(
          "啟用後，管理金鑰將隨機產生並儲存在 CanoKey 中，後續管理操作只需驗證 PIN。PUK 將被鎖定，無法再用於重設或解鎖 PIN。啟用期間也無法修改 PIN 和 PUK 的重試次數。",
        ),
    "pivEnablePinProtectedManagementKeySuccess":
        MessageLookupByLibrary.simpleMessage("管理金鑰已由 PIN 保護"),
    "pivEndEntityConstraint": MessageLookupByLibrary.simpleMessage(
      "標示為非 CA 憑證（CA=false）",
    ),
    "pivExpired": MessageLookupByLibrary.simpleMessage("憑證已過期"),
    "pivExport": MessageLookupByLibrary.simpleMessage("匯出"),
    "pivExportCertificate": MessageLookupByLibrary.simpleMessage("匯出憑證"),
    "pivExportDescription": MessageLookupByLibrary.simpleMessage(
      "將憑證或公開金鑰儲存為檔案。",
    ),
    "pivExportPublicKey": MessageLookupByLibrary.simpleMessage("匯出公開金鑰"),
    "pivExtendedAlgorithmCompatibilityWarning":
        MessageLookupByLibrary.simpleMessage("請先確認您要使用的軟體支援此演算法。"),
    "pivExtendedKeyUsage": MessageLookupByLibrary.simpleMessage("延伸金鑰用途（EKU）"),
    "pivExtensionsDescription": MessageLookupByLibrary.simpleMessage(
      "設定憑證的基本限制、金鑰用途與延伸金鑰用途。",
    ),
    "pivFile": MessageLookupByLibrary.simpleMessage("檔案"),
    "pivFileSigningFailed": MessageLookupByLibrary.simpleMessage("檔案簽章失敗"),
    "pivGeneralGroup": MessageLookupByLibrary.simpleMessage("RSA 與橢圓曲線"),
    "pivGeneralHint": MessageLookupByLibrary.simpleMessage(
      "可用於簽章，其他用途視演算法和目標軟體而定。",
    ),
    "pivGenerate": MessageLookupByLibrary.simpleMessage("產生"),
    "pivGenerateCsr": MessageLookupByLibrary.simpleMessage("產生 CSR"),
    "pivGenerateCsrFailed": MessageLookupByLibrary.simpleMessage("產生 CSR 失敗"),
    "pivGenerateKey": MessageLookupByLibrary.simpleMessage("產生金鑰"),
    "pivGenerateKeyFailed": MessageLookupByLibrary.simpleMessage("產生金鑰失敗"),
    "pivGenerateX25519": MessageLookupByLibrary.simpleMessage("產生 X25519"),
    "pivGenerateX25519Key": MessageLookupByLibrary.simpleMessage(
      "產生 X25519 金鑰",
    ),
    "pivGenerateX25519KeyFailed": MessageLookupByLibrary.simpleMessage(
      "產生 X25519 金鑰失敗",
    ),
    "pivGeneratingCsr": MessageLookupByLibrary.simpleMessage("產生 CSR"),
    "pivGeneratingKey": m19,
    "pivGeneratingX25519Key": MessageLookupByLibrary.simpleMessage(
      "產生 X25519 金鑰",
    ),
    "pivHideKey": MessageLookupByLibrary.simpleMessage("隱藏管理金鑰"),
    "pivImport": MessageLookupByLibrary.simpleMessage("匯入"),
    "pivImportFailed": MessageLookupByLibrary.simpleMessage("匯入失敗"),
    "pivImportMaterial": MessageLookupByLibrary.simpleMessage("匯入金鑰或憑證"),
    "pivImportReplace": MessageLookupByLibrary.simpleMessage("匯入金鑰並替換憑證"),
    "pivImportSucceeded": MessageLookupByLibrary.simpleMessage("匯入成功"),
    "pivImportWillReplaceCertificate": MessageLookupByLibrary.simpleMessage(
      "本次匯入會替換此槽位中現有的憑證。",
    ),
    "pivImportWillReplacePrivateKey": MessageLookupByLibrary.simpleMessage(
      "本次匯入會替換此槽位中現有的私密金鑰。",
    ),
    "pivImportingPrivateKey": MessageLookupByLibrary.simpleMessage("匯入私密金鑰"),
    "pivInvalidAlgorithmId": MessageLookupByLibrary.simpleMessage("ID 已保留或重複"),
    "pivInvalidCiphertextLength": m20,
    "pivInvalidPeerLength": m21,
    "pivInvalidSeedLength": m22,
    "pivKeep": MessageLookupByLibrary.simpleMessage("保留"),
    "pivKeepOldCert": MessageLookupByLibrary.simpleMessage(
      "原憑證會保留在槽位中，可能與新金鑰不符。",
    ),
    "pivKemGroup": MessageLookupByLibrary.simpleMessage("金鑰封裝"),
    "pivKemHint": MessageLookupByLibrary.simpleMessage(
      "透過解封裝密文取得共用金鑰。不能簽章或產生 CSR。",
    ),
    "pivKeyGenerated": MessageLookupByLibrary.simpleMessage("金鑰已產生"),
    "pivKeyManagement": MessageLookupByLibrary.simpleMessage(
      "金鑰管理（Key Management）",
    ),
    "pivKeyMoved": MessageLookupByLibrary.simpleMessage("金鑰已移動"),
    "pivKeyNotReadable": MessageLookupByLibrary.simpleMessage(
      "無法重用目前的金鑰，繼續會產生新金鑰。",
    ),
    "pivKeyOnlyKeepsCertificate": MessageLookupByLibrary.simpleMessage(
      "只匯入私密金鑰會保留現有憑證。如憑證不再相符，請替換或清空憑證。",
    ),
    "pivKeyOperationsDescription": MessageLookupByLibrary.simpleMessage(
      "為訊息或檔案簽署，或驗證檔案簽章。",
    ),
    "pivKeyOptions": MessageLookupByLibrary.simpleMessage("金鑰選項"),
    "pivKeyPartial": MessageLookupByLibrary.simpleMessage(
      "金鑰已產生，後續步驟未完成。請核對後使用現有金鑰繼續。",
    ),
    "pivKeyUsage": MessageLookupByLibrary.simpleMessage("金鑰用途（Key Usage）"),
    "pivKeyUsageCritical": MessageLookupByLibrary.simpleMessage("要求驗證端檢查金鑰用途"),
    "pivLastTry": MessageLookupByLibrary.simpleMessage("PIN 僅剩 1 次機會，請先核對。"),
    "pivLimitedMap": MessageLookupByLibrary.simpleMessage(
      "演算法 ID 資訊不完整，僅顯示標準演算法。",
    ),
    "pivMacOsApply": MessageLookupByLibrary.simpleMessage("套用 macOS 登入建議設定"),
    "pivMacOsAuthenticationSlot": MessageLookupByLibrary.simpleMessage(
      "9A · 身分驗證",
    ),
    "pivMacOsDescription": MessageLookupByLibrary.simpleMessage(
      "9A 槽位中的金鑰和憑證用於 macOS 登入時的身分驗證。還需設定 9D 槽位，用於解鎖登入鑰匙圈。",
    ),
    "pivMacOsGuide": MessageLookupByLibrary.simpleMessage(
      "設定 9A 槽位用於登入時的身分驗證，設定 9D 槽位用於解鎖登入鑰匙圈。完成後，請重新插入 CanoKey，並依照 macOS 的提示，將智慧卡與您的使用者帳號配對。",
    ),
    "pivMacOsGuideTitle": MessageLookupByLibrary.simpleMessage(
      "使用 CanoKey 登入 macOS",
    ),
    "pivMacOsKeychainDescription": MessageLookupByLibrary.simpleMessage(
      "9D 槽位中的金鑰和憑證用於解鎖 macOS 登入鑰匙圈。還需設定 9A 槽位，用於登入時的身分驗證。",
    ),
    "pivMacOsKeychainSlot": MessageLookupByLibrary.simpleMessage("9D · 解鎖鑰匙圈"),
    "pivMacOsOtherSlot": MessageLookupByLibrary.simpleMessage(
      "使用 CanoKey 登入 macOS，需要設定 9A 和 9D 兩個槽位。",
    ),
    "pivMacOsSlotApplied": m23,
    "pivMacSetupConsent": MessageLookupByLibrary.simpleMessage(
      "我確認替換上面列出的金鑰或憑證。被替換的金鑰無法復原。",
    ),
    "pivMacSetupCreate": MessageLookupByLibrary.simpleMessage("產生金鑰和憑證"),
    "pivMacSetupCredentials": MessageLookupByLibrary.simpleMessage(
      "請輸入 PIV PIN 和管理金鑰。",
    ),
    "pivMacSetupDone": MessageLookupByLibrary.simpleMessage(
      "CanoKey 設定完成。請重新插入 CanoKey，依照 macOS 提示與您的登入帳號配對。",
    ),
    "pivMacSetupError": MessageLookupByLibrary.simpleMessage(
      "檢查或設定失敗。請檢查連線、PIV PIN 和管理金鑰後再試一次。已完成的設定會保留。無法讀取金鑰資訊的舊版韌體不支援此功能。",
    ),
    "pivMacSetupFinished": MessageLookupByLibrary.simpleMessage("已完成"),
    "pivMacSetupInspect": MessageLookupByLibrary.simpleMessage("重新檢查"),
    "pivMacSetupIntro": MessageLookupByLibrary.simpleMessage(
      "設定 macOS 登入所需的金鑰和憑證。將檢查 9A 和 9D 槽位，並保留符合要求的現有內容。",
    ),
    "pivMacSetupInvalid": MessageLookupByLibrary.simpleMessage(
      "PIV PIN 或管理金鑰的格式不正確，請檢查後再試一次。",
    ),
    "pivMacSetupIssue": MessageLookupByLibrary.simpleMessage("保留現有金鑰，產生憑證"),
    "pivMacSetupKeep": MessageLookupByLibrary.simpleMessage("保留現有設定"),
    "pivMacSetupManagementKey": MessageLookupByLibrary.simpleMessage(
      "管理金鑰（十六進位）",
    ),
    "pivMacSetupReplaceCert": MessageLookupByLibrary.simpleMessage(
      "保留現有金鑰，替換憑證",
    ),
    "pivMacSetupReplaceKey": MessageLookupByLibrary.simpleMessage("替換金鑰和憑證"),
    "pivMacSetupStart": MessageLookupByLibrary.simpleMessage("開始設定"),
    "pivMacSetupTitle": MessageLookupByLibrary.simpleMessage("設定 macOS 登入"),
    "pivMacSetupWorking": MessageLookupByLibrary.simpleMessage("正在設定"),
    "pivMainSlots": MessageLookupByLibrary.simpleMessage("主要槽位"),
    "pivManage": MessageLookupByLibrary.simpleMessage("管理"),
    "pivManagementKey": MessageLookupByLibrary.simpleMessage("管理金鑰"),
    "pivManagementKeyAuthentication": MessageLookupByLibrary.simpleMessage(
      "管理金鑰驗證方式",
    ),
    "pivManagementKeyCardStateChanged": MessageLookupByLibrary.simpleMessage(
      "卡片或管理資料與本次待完成操作不一致，未執行寫入。請換回原卡，並保留新舊金鑰。",
    ),
    "pivManagementKeyChangeFailed": MessageLookupByLibrary.simpleMessage(
      "管理金鑰未變更。請檢查 PIN、目前管理金鑰和連線後重試。",
    ),
    "pivManagementKeyChangeOutcomeUnknown":
        MessageLookupByLibrary.simpleMessage(
          "通訊中斷，尚未確認金鑰是否已變更。請保留新舊金鑰，貼上同一張卡後點選「繼續」，先確認目前有效金鑰，再處理剩餘步驟。",
        ),
    "pivManagementKeyChangeSafetyHint": MessageLookupByLibrary.simpleMessage(
      "完成前請保持貼卡。若中斷，請保留新舊金鑰並繼續本次操作。待完成資訊僅暫存在目前 PIV 頁面記憶體中，離開頁面或關閉應用程式前請儲存金鑰。",
    ),
    "pivManagementKeyChangedProtectionIncomplete":
        MessageLookupByLibrary.simpleMessage(
          "新管理金鑰已生效，但 PIN 保護副本尚未完成更新。請保留新金鑰，貼穩同一張卡後點選「繼續」，完成剩餘步驟，不會再次變更金鑰。",
        ),
    "pivManagementKeyContinuationAuthenticationFailed":
        MessageLookupByLibrary.simpleMessage(
          "無法使用預期管理金鑰確認本次操作，未執行寫入。請保留新舊金鑰，並確認使用的是原卡。",
        ),
    "pivManagementKeyPreviousStillActive": MessageLookupByLibrary.simpleMessage(
      "原金鑰仍然有效，本次變更尚未確認。已保留輸入，請核對後再次儲存，明確重試本次變更。",
    ),
    "pivManagementKeyVerificationFailed": MessageLookupByLibrary.simpleMessage(
      "管理金鑰驗證失敗",
    ),
    "pivManualManagementKey": MessageLookupByLibrary.simpleMessage("手動輸入管理金鑰"),
    "pivManualManagementKeyDescription": MessageLookupByLibrary.simpleMessage(
      "為本次操作輸入 24 位元組管理金鑰。",
    ),
    "pivMessage": MessageLookupByLibrary.simpleMessage("訊息"),
    "pivMessageSigningFailed": MessageLookupByLibrary.simpleMessage("訊息簽章失敗"),
    "pivModifyWithCaution": MessageLookupByLibrary.simpleMessage("請謹慎修改"),
    "pivMoveKey": MessageLookupByLibrary.simpleMessage("移動金鑰"),
    "pivMoveKeyFailed": MessageLookupByLibrary.simpleMessage(
      "移動失敗，請選擇沒有金鑰的目標槽位。",
    ),
    "pivMoveKeyFrom": m24,
    "pivMoveKeyPrompt": MessageLookupByLibrary.simpleMessage(
      "僅移動私密金鑰；憑證會保留在原來的槽位中。",
    ),
    "pivNameColumn": MessageLookupByLibrary.simpleMessage("名稱"),
    "pivNewManagementKey": MessageLookupByLibrary.simpleMessage("新管理金鑰"),
    "pivNewPUK": MessageLookupByLibrary.simpleMessage("新 PUK"),
    "pivNoCertificate": MessageLookupByLibrary.simpleMessage("無憑證"),
    "pivNoEmptyDestinationSlot": MessageLookupByLibrary.simpleMessage(
      "沒有可接收金鑰的空槽位。",
    ),
    "pivNoExtensions": MessageLookupByLibrary.simpleMessage(
      "擴充已關閉，僅顯示標準 PIV 演算法。",
    ),
    "pivNoFileSelected": MessageLookupByLibrary.simpleMessage("未選擇檔案"),
    "pivNoPublicKeyAvailable": MessageLookupByLibrary.simpleMessage(
      "沒有可用的公開金鑰",
    ),
    "pivNoRecovery": MessageLookupByLibrary.simpleMessage(
      "PIN 已鎖定，無法用 PUK 解鎖。",
    ),
    "pivNoRetired": MessageLookupByLibrary.simpleMessage("尚無使用中的歷史插槽"),
    "pivNotChecked": MessageLookupByLibrary.simpleMessage("尚未核對公鑰"),
    "pivNotSelected": MessageLookupByLibrary.simpleMessage("未選擇"),
    "pivNotYetValid": MessageLookupByLibrary.simpleMessage("憑證尚未生效"),
    "pivNothingWritten": MessageLookupByLibrary.simpleMessage(
      "未寫入，請檢查卡片和驗證資訊。",
    ),
    "pivOccupiedSlots": m25,
    "pivOldManagementKey": MessageLookupByLibrary.simpleMessage("目前管理金鑰"),
    "pivOldPUK": MessageLookupByLibrary.simpleMessage("目前 PUK"),
    "pivOpenSlot": MessageLookupByLibrary.simpleMessage("金鑰與憑證操作"),
    "pivOperationRequiresPin": MessageLookupByLibrary.simpleMessage(
      "此操作本身還需要驗證 PIN。",
    ),
    "pivOrganization": MessageLookupByLibrary.simpleMessage("組織"),
    "pivOrganizationalUnit": MessageLookupByLibrary.simpleMessage("組織單位"),
    "pivOrigin": MessageLookupByLibrary.simpleMessage("來源"),
    "pivOriginGenerated": MessageLookupByLibrary.simpleMessage("在 CanoKey 上產生"),
    "pivOriginImported": MessageLookupByLibrary.simpleMessage("從檔案匯入"),
    "pivOverwrite": MessageLookupByLibrary.simpleMessage("覆蓋"),
    "pivOverwriteKey": MessageLookupByLibrary.simpleMessage("覆蓋金鑰"),
    "pivOverwriteKeyPrompt": m26,
    "pivPageDescription": MessageLookupByLibrary.simpleMessage(
      "管理 CanoKey 中的 PIV 金鑰、憑證和 PIN。",
    ),
    "pivPageTitle": MessageLookupByLibrary.simpleMessage("PIV"),
    "pivPinAndTouchPolicy": MessageLookupByLibrary.simpleMessage("PIN 和觸碰策略"),
    "pivPinDescription": MessageLookupByLibrary.simpleMessage("用於使用者身分驗證"),
    "pivPinManagement": MessageLookupByLibrary.simpleMessage("管理 PIN"),
    "pivPinPolicy": MessageLookupByLibrary.simpleMessage("PIN 策略"),
    "pivPinPolicyAlways": MessageLookupByLibrary.simpleMessage("每次驗證"),
    "pivPinPolicyChip": m27,
    "pivPinPolicyDefault": MessageLookupByLibrary.simpleMessage("預設"),
    "pivPinPolicyNever": MessageLookupByLibrary.simpleMessage("從不驗證"),
    "pivPinPolicyOnce": MessageLookupByLibrary.simpleMessage("工作階段內驗證一次"),
    "pivPinProtectedKeyOnCard": MessageLookupByLibrary.simpleMessage(
      "使用 PIN 驗證",
    ),
    "pivPinProtectedManagementKeyDescription":
        MessageLookupByLibrary.simpleMessage("使用 PIN 解鎖儲存在卡內的管理金鑰。"),
    "pivPinRetries": MessageLookupByLibrary.simpleMessage("PIN 重試次數"),
    "pivPostQuantumCertificateGenerationDisabled":
        MessageLookupByLibrary.simpleMessage("此演算法不支援產生 CSR、自我簽署憑證或金鑰證明。"),
    "pivPrintedDataWarning": MessageLookupByLibrary.simpleMessage(
      "警告：啟用 PIN-only 模式後，切勿覆寫 PRINTED（Printed Information）資料物件。該物件儲存著受 PIN 保護的管理金鑰，覆寫它將導致金鑰遺失，失去對 PIV 應用程式的管理權限。",
    ),
    "pivPrivateKey": MessageLookupByLibrary.simpleMessage("私密金鑰"),
    "pivProvisioning": MessageLookupByLibrary.simpleMessage("設定"),
    "pivProvisioningDescription": MessageLookupByLibrary.simpleMessage(
      "為此槽位產生或匯入金鑰和憑證。",
    ),
    "pivPublicKey": MessageLookupByLibrary.simpleMessage("公開金鑰"),
    "pivPukDescription": MessageLookupByLibrary.simpleMessage("用於解除 PIN 鎖定"),
    "pivPukRetries": MessageLookupByLibrary.simpleMessage("PUK 重試次數"),
    "pivRandomManagementKey": MessageLookupByLibrary.simpleMessage("隨機產生"),
    "pivRecovery": MessageLookupByLibrary.simpleMessage("PIN 已鎖定，請使用 PUK 解鎖。"),
    "pivReplace": MessageLookupByLibrary.simpleMessage("替換"),
    "pivReplaceBoth": MessageLookupByLibrary.simpleMessage("替換金鑰和憑證"),
    "pivReplaceCertificate": MessageLookupByLibrary.simpleMessage("替換憑證"),
    "pivReplaceKey": MessageLookupByLibrary.simpleMessage("替換私鑰"),
    "pivRetired1": MessageLookupByLibrary.simpleMessage("歷史金鑰 1"),
    "pivRetired2": MessageLookupByLibrary.simpleMessage("歷史金鑰 2"),
    "pivRetiredSlot": m28,
    "pivRetiredSlots": MessageLookupByLibrary.simpleMessage("歷史金鑰槽位"),
    "pivRetries": m29,
    "pivRetriesRemaining": MessageLookupByLibrary.simpleMessage("剩餘嘗試次數"),
    "pivRetriesUnknown": MessageLookupByLibrary.simpleMessage("剩餘次數：未知"),
    "pivRetryReset": MessageLookupByLibrary.simpleMessage("重設 PIN、PUK 和重試次數"),
    "pivReuse": MessageLookupByLibrary.simpleMessage("使用現有金鑰"),
    "pivReview": MessageLookupByLibrary.simpleMessage("確認"),
    "pivReviewChanges": MessageLookupByLibrary.simpleMessage("核對變更"),
    "pivSavePem": MessageLookupByLibrary.simpleMessage("儲存 PEM"),
    "pivSelectCertificateOrKeyFirst": MessageLookupByLibrary.simpleMessage(
      "請先選擇憑證或私密金鑰。",
    ),
    "pivSelectFile": MessageLookupByLibrary.simpleMessage("選擇檔案"),
    "pivSelectFileAndSignatureFirst": MessageLookupByLibrary.simpleMessage(
      "請先選擇原始檔案和簽章檔案。",
    ),
    "pivSelectFileFirst": MessageLookupByLibrary.simpleMessage("請先選擇檔案。"),
    "pivSelectFileHint": MessageLookupByLibrary.simpleMessage("私密金鑰檔案不能有密碼保護。"),
    "pivSelectFilePrompt": MessageLookupByLibrary.simpleMessage(
      "選擇 PEM 或 DER 格式的憑證或私密金鑰檔案",
    ),
    "pivSelectForSigning": MessageLookupByLibrary.simpleMessage("用於簽署檔案和訊息。"),
    "pivSelectSeedFile": MessageLookupByLibrary.simpleMessage("選擇原始種子檔案"),
    "pivSelfSign": MessageLookupByLibrary.simpleMessage("產生自我簽署憑證"),
    "pivSelfSignCertificate": MessageLookupByLibrary.simpleMessage("產生自我簽署憑證"),
    "pivSelfSignedCertificateWarning": MessageLookupByLibrary.simpleMessage(
      "自我簽署憑證可能需要在使用的軟體中手動設為受信任憑證。請先確認該軟體支援自我簽署憑證。",
    ),
    "pivSetPinPukRetries": MessageLookupByLibrary.simpleMessage(
      "設定 PIN/PUK 重試次數",
    ),
    "pivSetPinPukRetriesPrompt": MessageLookupByLibrary.simpleMessage(
      "修改重試次數會將 PIN 重置為 123456，PUK 重置為 12345678。請先關閉「使用 PIN 保護管理金鑰」。",
    ),
    "pivSetRetriesFailed": MessageLookupByLibrary.simpleMessage("設定重試次數失敗"),
    "pivSetRetriesMetadataFailed": MessageLookupByLibrary.simpleMessage(
      "重試次數已修改，但部分管理資訊未能儲存。PIN 已重置為 123456，PUK 已重置為 12345678。請重新讀取 CanoKey，檢查目前狀態。",
    ),
    "pivSetRetriesSuccess": MessageLookupByLibrary.simpleMessage(
      "重試次數已修改，PIN 已重置為 123456，PUK 已重置為 12345678。",
    ),
    "pivSha256Fingerprint": MessageLookupByLibrary.simpleMessage("SHA-256 指紋"),
    "pivShowKey": MessageLookupByLibrary.simpleMessage("顯示管理金鑰"),
    "pivSign": MessageLookupByLibrary.simpleMessage("簽章"),
    "pivSignFile": MessageLookupByLibrary.simpleMessage("檔案簽章"),
    "pivSignFilePrompt": MessageLookupByLibrary.simpleMessage(
      "使用此金鑰為檔案簽署。簽章將另存為檔案，不會修改原始檔案。",
    ),
    "pivSignHint": MessageLookupByLibrary.simpleMessage("僅用於簽章，請確認目標軟體支援此演算法。"),
    "pivSignMessage": MessageLookupByLibrary.simpleMessage("訊息簽章"),
    "pivSignature": MessageLookupByLibrary.simpleMessage(
      "簽章（Digital Signature）",
    ),
    "pivSignatureAlgorithm": MessageLookupByLibrary.simpleMessage("簽章演算法"),
    "pivSignatureFile": MessageLookupByLibrary.simpleMessage("簽章檔案"),
    "pivSignatureHex": MessageLookupByLibrary.simpleMessage("簽章（十六進位）"),
    "pivSignatureVerificationFailed": MessageLookupByLibrary.simpleMessage(
      "簽章驗證失敗",
    ),
    "pivSignatureVerified": MessageLookupByLibrary.simpleMessage("簽章驗證通過"),
    "pivSigningGroup": MessageLookupByLibrary.simpleMessage("數位簽章"),
    "pivSigningLimit": MessageLookupByLibrary.simpleMessage(
      "支援簽章。自簽憑證只能匯出為 PEM，無法存入槽位。",
    ),
    "pivSlotAuthenticationHint": MessageLookupByLibrary.simpleMessage(
      "用於登入時的身分驗證，請選擇支援簽章的金鑰演算法。",
    ),
    "pivSlotCardAuthenticationHint": MessageLookupByLibrary.simpleMessage(
      "用於驗證智慧卡身分，是否需要 PIN 取決於使用情境。",
    ),
    "pivSlotCardChanged": MessageLookupByLibrary.simpleMessage(
      "偵測到另一把 CanoKey，操作已中止。請換回原卡重試，或重新整理 PIV 以使用這張卡。",
    ),
    "pivSlotCertificateOnly": MessageLookupByLibrary.simpleMessage("僅憑證"),
    "pivSlotCleared": MessageLookupByLibrary.simpleMessage("槽位已清空"),
    "pivSlotColumn": MessageLookupByLibrary.simpleMessage("槽位"),
    "pivSlotKeyAndCertificate": MessageLookupByLibrary.simpleMessage("金鑰與憑證"),
    "pivSlotKeyManagementHint": MessageLookupByLibrary.simpleMessage(
      "用於解密或金鑰協議。X25519 和 X448 僅支援金鑰協議。",
    ),
    "pivSlotKeyOnly": MessageLookupByLibrary.simpleMessage("僅金鑰"),
    "pivSlotRetiredHint": MessageLookupByLibrary.simpleMessage(
      "儲存舊的解密金鑰和憑證，以便繼續讀取以前加密的資料。",
    ),
    "pivSlotShortcut": MessageLookupByLibrary.simpleMessage("金鑰與憑證槽位"),
    "pivSlotSignatureHint": MessageLookupByLibrary.simpleMessage(
      "用於數位簽章，預設每次簽署都需要驗證 PIN。",
    ),
    "pivSlots": MessageLookupByLibrary.simpleMessage("憑證槽位"),
    "pivSlotsDescription": MessageLookupByLibrary.simpleMessage(
      "每個槽位用於存放一組金鑰和憑證。",
    ),
    "pivSlotsHint": MessageLookupByLibrary.simpleMessage("選擇槽位檢視或管理憑證"),
    "pivSlotsTitle": MessageLookupByLibrary.simpleMessage("憑證槽位"),
    "pivStateChanged": MessageLookupByLibrary.simpleMessage(
      "卡片或槽位與預覽不符，或無法核對。未執行寫入。",
    ),
    "pivStatusBlocked": MessageLookupByLibrary.simpleMessage("已鎖定"),
    "pivStatusConfigured": MessageLookupByLibrary.simpleMessage("已設定"),
    "pivStatusEmpty": MessageLookupByLibrary.simpleMessage("未設定"),
    "pivStatusReady": MessageLookupByLibrary.simpleMessage("正常"),
    "pivStatusUnknown": MessageLookupByLibrary.simpleMessage("未知"),
    "pivStoreManagementKeyOnCard": MessageLookupByLibrary.simpleMessage(
      "將新管理金鑰儲存在卡內",
    ),
    "pivStoreManagementKeyOnCardPrompt": MessageLookupByLibrary.simpleMessage(
      "儲存在 CanoKey 後，管理操作只需驗證 PIN。PUK 將被鎖定，無法再用於重設或解鎖 PIN。",
    ),
    "pivSubjectDescription": MessageLookupByLibrary.simpleMessage(
      "填寫憑證持有者的名稱、組織等資訊。",
    ),
    "pivTouchPolicy": MessageLookupByLibrary.simpleMessage("觸碰策略"),
    "pivTouchPolicyAlways": MessageLookupByLibrary.simpleMessage("每次觸碰"),
    "pivTouchPolicyCached": MessageLookupByLibrary.simpleMessage(
      "觸碰後 15 秒內免確認",
    ),
    "pivTouchPolicyChip": m30,
    "pivTouchPolicyDefault": MessageLookupByLibrary.simpleMessage("預設"),
    "pivTouchPolicyNever": MessageLookupByLibrary.simpleMessage("無需觸碰"),
    "pivTransfer": MessageLookupByLibrary.simpleMessage("匯入/匯出"),
    "pivUnblockPin": MessageLookupByLibrary.simpleMessage("解鎖 PIN"),
    "pivUnblockPinPrompt": MessageLookupByLibrary.simpleMessage(
      "輸入目前 PUK 並設定新的 PIN。",
    ),
    "pivUnchanged": MessageLookupByLibrary.simpleMessage("未變更"),
    "pivUnknownKey": MessageLookupByLibrary.simpleMessage(
      "目前無法確認是否存在私鑰，繼續可能覆寫原私鑰。",
    ),
    "pivUnsupportedImportFile": MessageLookupByLibrary.simpleMessage(
      "不支援的檔案。請使用 PEM 或 DER 格式的憑證/私密金鑰檔案。",
    ),
    "pivUsageClientAuth": MessageLookupByLibrary.simpleMessage("用戶端身分驗證"),
    "pivUsageCodeSigning": MessageLookupByLibrary.simpleMessage("程式碼簽署"),
    "pivUsageContentCommitment": MessageLookupByLibrary.simpleMessage("不可否認性"),
    "pivUsageDataEncipherment": MessageLookupByLibrary.simpleMessage("資料加密"),
    "pivUsageDigitalSignature": MessageLookupByLibrary.simpleMessage("數位簽章"),
    "pivUsageEmailProtection": MessageLookupByLibrary.simpleMessage("電子郵件保護"),
    "pivUsageKeyAgreement": MessageLookupByLibrary.simpleMessage("金鑰協議"),
    "pivUsageKeyEncipherment": MessageLookupByLibrary.simpleMessage("金鑰加密"),
    "pivUsageOmitted": MessageLookupByLibrary.simpleMessage("留空表示不加入此用途限制。"),
    "pivUsageServerAuth": MessageLookupByLibrary.simpleMessage("伺服器身分驗證"),
    "pivUsageSmartCardLogon": MessageLookupByLibrary.simpleMessage("智慧卡登入"),
    "pivUseDefaultManagementKey": MessageLookupByLibrary.simpleMessage("使用預設值"),
    "pivValidityDays": MessageLookupByLibrary.simpleMessage("有效天數"),
    "pivVerify": MessageLookupByLibrary.simpleMessage("驗證"),
    "pivVerifyFile": MessageLookupByLibrary.simpleMessage("驗證檔案簽章"),
    "pivVerifyFileSignature": MessageLookupByLibrary.simpleMessage("驗證檔案簽章"),
    "pivVerifyFileSignaturePrompt": MessageLookupByLibrary.simpleMessage(
      "選擇原始檔案和對應的簽章檔案，使用此槽位的公開金鑰驗證簽章。",
    ),
    "pivVerifyManagementKey": MessageLookupByLibrary.simpleMessage("驗證管理金鑰"),
    "pivVerifyPinAndManagementKey": MessageLookupByLibrary.simpleMessage(
      "輸入 PIN 和管理金鑰",
    ),
    "pivViewCertificate": MessageLookupByLibrary.simpleMessage("檢視憑證"),
    "pivWillKeepKey": MessageLookupByLibrary.simpleMessage("私鑰和使用原則保持不變。"),
    "pivWriteCertWarning": MessageLookupByLibrary.simpleMessage(
      "原憑證將被覆寫。如需保留，請先匯出。",
    ),
    "pivWriteKeyWarning": MessageLookupByLibrary.simpleMessage(
      "替換私鑰後無法復原，可能導致無法登入或解密檔案。",
    ),
    "pivWriteUnknown": MessageLookupByLibrary.simpleMessage(
      "寫入結果待確認。請先在原卡上核對槽位，避免重複寫入。",
    ),
    "pivX25519CannotUseCertificate": MessageLookupByLibrary.simpleMessage(
      "X25519 和 X448 不能搭配憑證使用。請只匯入金鑰。",
    ),
    "pivX25519CertificateDisabled": MessageLookupByLibrary.simpleMessage(
      "X25519 和 X448 不支援 CSR 和憑證。",
    ),
    "pivX25519KeyGenerated": MessageLookupByLibrary.simpleMessage(
      "X25519 金鑰已產生",
    ),
    "pivX25519OnlyIn9D": MessageLookupByLibrary.simpleMessage(
      "X25519 和 X448 金鑰只支援匯入金鑰管理槽位 9D。",
    ),
    "play": MessageLookupByLibrary.simpleMessage("播放"),
    "pollCanceled": MessageLookupByLibrary.simpleMessage("您沒有選擇任何 CanoKey"),
    "pollCanoKey": MessageLookupByLibrary.simpleMessage(
      "請點選右上角重新整理按鈕讀取 CanoKey",
    ),
    "privacyConsentAfterLink": MessageLookupByLibrary.simpleMessage(
      "》後繼續使用。我們將嚴格按照政策收集、使用和保護您的個人資訊。",
    ),
    "privacyConsentBeforeLink": MessageLookupByLibrary.simpleMessage(
      "感謝您使用 CanoKey Console。請仔細閱讀並同意《",
    ),
    "privacyConsentTitle": MessageLookupByLibrary.simpleMessage("隱私權政策提示"),
    "privacyPolicy": MessageLookupByLibrary.simpleMessage("隱私權政策"),
    "readDevice": MessageLookupByLibrary.simpleMessage("讀取裝置"),
    "readKey": MessageLookupByLibrary.simpleMessage("讀取 CanoKey"),
    "readerAutomatic": MessageLookupByLibrary.simpleMessage("自動連線"),
    "readerDenied": MessageLookupByLibrary.simpleMessage("USB 權限遭拒，請重新選擇讀卡機"),
    "readerEmpty": MessageLookupByLibrary.simpleMessage("未偵測到外接讀卡機"),
    "readerExternal": MessageLookupByLibrary.simpleMessage("外接 NFC 讀卡機"),
    "readerFailed": MessageLookupByLibrary.simpleMessage("讀取失敗，請移開後重新放上"),
    "readerMissing": MessageLookupByLibrary.simpleMessage("請接上選定的讀卡機"),
    "readerMode": MessageLookupByLibrary.simpleMessage("連線方式"),
    "readerReading": MessageLookupByLibrary.simpleMessage("正在讀取 CanoKey…"),
    "readerReady": MessageLookupByLibrary.simpleMessage("已透過 NFC 連線"),
    "readerUnsupported": MessageLookupByLibrary.simpleMessage(
      "無法辨識這張卡，請放上 CanoKey",
    ),
    "readerWaiting": MessageLookupByLibrary.simpleMessage("請將 CanoKey 放在讀卡機上"),
    "readingAlertMessage": MessageLookupByLibrary.simpleMessage(
      "請讓 CanoKey 靠近手機，直到讀取完成。",
    ),
    "recoveryReset": MessageLookupByLibrary.simpleMessage("復原與重設"),
    "refresh": MessageLookupByLibrary.simpleMessage("重新整理"),
    "reset": MessageLookupByLibrary.simpleMessage("重置"),
    "revealSecret": MessageLookupByLibrary.simpleMessage("顯示金鑰"),
    "save": MessageLookupByLibrary.simpleMessage("儲存"),
    "savePinOnDevice": MessageLookupByLibrary.simpleMessage("在此裝置上儲存 PIN"),
    "search": MessageLookupByLibrary.simpleMessage("搜尋"),
    "seconds": MessageLookupByLibrary.simpleMessage("秒"),
    "select": MessageLookupByLibrary.simpleMessage("選擇"),
    "settings": MessageLookupByLibrary.simpleMessage("設定"),
    "settingsAppearance": MessageLookupByLibrary.simpleMessage("外觀"),
    "settingsAppletStorageUsage": MessageLookupByLibrary.simpleMessage(
      "各應用程式使用空間",
    ),
    "settingsAppletSwitches": MessageLookupByLibrary.simpleMessage("應用程式開關"),
    "settingsAppletSwitchesDescription": MessageLookupByLibrary.simpleMessage(
      "選擇要啟用的應用程式及其可用的通訊方式。",
    ),
    "settingsChangeLanguage": MessageLookupByLibrary.simpleMessage("修改語言"),
    "settingsChipId": MessageLookupByLibrary.simpleMessage("晶片 ID"),
    "settingsClearPinCache": MessageLookupByLibrary.simpleMessage(
      "清除儲存在本機的 PIN",
    ),
    "settingsClearPinCachePrompt": MessageLookupByLibrary.simpleMessage(
      "確定要清除儲存在本機的所有 PIN 嗎？",
    ),
    "settingsCoreCommit": MessageLookupByLibrary.simpleMessage("韌體原始碼版本"),
    "settingsDescription": MessageLookupByLibrary.simpleMessage(
      "查看 CanoKey 資訊，設定裝置功能和應用程式偏好。",
    ),
    "settingsDeviceActions": MessageLookupByLibrary.simpleMessage("裝置操作"),
    "settingsDeviceSettings": MessageLookupByLibrary.simpleMessage("裝置設定"),
    "settingsFirmwareVersion": MessageLookupByLibrary.simpleMessage("韌體版本"),
    "settingsFixNFC": MessageLookupByLibrary.simpleMessage("修復 NFC"),
    "settingsFixNFCSuccess": MessageLookupByLibrary.simpleMessage("修復 NFC 成功"),
    "settingsHotp": MessageLookupByLibrary.simpleMessage("觸碰時輸出 HOTP"),
    "settingsInfo": MessageLookupByLibrary.simpleMessage("CanoKey 資訊"),
    "settingsInputPin": MessageLookupByLibrary.simpleMessage("管理 PIN 驗證"),
    "settingsInputPinPrompt": MessageLookupByLibrary.simpleMessage(
      "請輸入管理 PIN，預設值為 123456。它與 WebAuthn、OpenPGP、PIV 等應用程式的 PIN 分開設定。",
    ),
    "settingsKeyboardLayout": MessageLookupByLibrary.simpleMessage("鍵盤配置"),
    "settingsKeyboardLayoutCurrent": m31,
    "settingsKeyboardLayoutCustom": MessageLookupByLibrary.simpleMessage(
      "自訂配置",
    ),
    "settingsKeyboardLayoutDefault": MessageLookupByLibrary.simpleMessage(
      "預設 / US QWERTY",
    ),
    "settingsKeyboardLayoutUnknown": MessageLookupByLibrary.simpleMessage("未知"),
    "settingsKeyboardLayoutUnknownPrompt": MessageLookupByLibrary.simpleMessage(
      "目前鍵盤配置是自訂配置。選擇內建配置後，現有配置將被替換。",
    ),
    "settingsKeyboardWithReturn": MessageLookupByLibrary.simpleMessage(
      "輸出驗證碼後按 Enter",
    ),
    "settingsLanguage": MessageLookupByLibrary.simpleMessage("語言"),
    "settingsModel": MessageLookupByLibrary.simpleMessage("型號"),
    "settingsNDEF": MessageLookupByLibrary.simpleMessage("NFC 標籤模式"),
    "settingsNDEFReadonly": MessageLookupByLibrary.simpleMessage("NFC 標籤唯讀"),
    "settingsOpenPgpCcId": MessageLookupByLibrary.simpleMessage(
      "OpenPGP (CCID)",
    ),
    "settingsOpenPgpNfc": MessageLookupByLibrary.simpleMessage("OpenPGP (NFC)"),
    "settingsOtherSettings": MessageLookupByLibrary.simpleMessage("應用程式偏好"),
    "settingsPassApplet": MessageLookupByLibrary.simpleMessage("Pass"),
    "settingsPivCcId": MessageLookupByLibrary.simpleMessage("PIV (CCID)"),
    "settingsPivNfc": MessageLookupByLibrary.simpleMessage("PIV (NFC)"),
    "settingsRead": MessageLookupByLibrary.simpleMessage(
      "插入 CanoKey 後讀取裝置，查看韌體版本及可用功能。",
    ),
    "settingsResetAirPresenceFailed": MessageLookupByLibrary.simpleMessage(
      "NFC 在場確認失敗。請將卡片完全移出感應區，再重新感應並重試。",
    ),
    "settingsResetAirPrompt": MessageLookupByLibrary.simpleMessage(
      "此操作會永久刪除 CanoKey Air 上的全部資料，僅在管理員 PIN 已鎖定時可用。請先將卡片完全移出 NFC 感應區。使用外接讀卡機時，放回卡片後點選重置。使用手機時，點選重置後依提示感應卡片。",
    ),
    "settingsResetAll": MessageLookupByLibrary.simpleMessage("重置 CanoKey"),
    "settingsResetAllPrompt": MessageLookupByLibrary.simpleMessage(
      "這會刪除裝置上的所有資料，無法復原。確認後，每次指示燈閃爍時都要觸碰 CanoKey，直到應用程式提示重設成功。",
    ),
    "settingsResetApplet": m32,
    "settingsResetConditionNotSatisfying": MessageLookupByLibrary.simpleMessage(
      "目前 PIN 尚未鎖定，無法重置。",
    ),
    "settingsResetConfirm": MessageLookupByLibrary.simpleMessage("重設整台裝置"),
    "settingsResetFailed": MessageLookupByLibrary.simpleMessage(
      "重置失敗，請檢查裝置連線後再試一次。",
    ),
    "settingsResetImpact": MessageLookupByLibrary.simpleMessage(
      "永久刪除裝置上的全部資料。",
    ),
    "settingsResetNDEF": MessageLookupByLibrary.simpleMessage("重置 NFC Tag"),
    "settingsResetOATH": MessageLookupByLibrary.simpleMessage("重置 OTP"),
    "settingsResetOpenPGP": MessageLookupByLibrary.simpleMessage("重置 OpenPGP"),
    "settingsResetPIV": MessageLookupByLibrary.simpleMessage("重置 PIV"),
    "settingsResetPass": MessageLookupByLibrary.simpleMessage("重置 Pass"),
    "settingsResetPresenceTestFailed": MessageLookupByLibrary.simpleMessage(
      "未及時觸碰 CanoKey。請再試一次，並在指示燈閃爍時觸碰。",
    ),
    "settingsResetSingle": MessageLookupByLibrary.simpleMessage("重設單一應用程式"),
    "settingsResetSuccess": MessageLookupByLibrary.simpleMessage("重置成功"),
    "settingsResetTitle": MessageLookupByLibrary.simpleMessage("重設整台 CanoKey？"),
    "settingsResetWebAuthn": MessageLookupByLibrary.simpleMessage(
      "重置 WebAuthn",
    ),
    "settingsSN": MessageLookupByLibrary.simpleMessage("序號"),
    "settingsSingleImpact": MessageLookupByLibrary.simpleMessage(
      "刪除所選應用程式中的資料，保留其他應用程式的資料。",
    ),
    "settingsStartPage": MessageLookupByLibrary.simpleMessage("起始頁"),
    "settingsStorageFree": MessageLookupByLibrary.simpleMessage("可用"),
    "settingsStorageUsage": MessageLookupByLibrary.simpleMessage("儲存用量"),
    "settingsThemeDark": MessageLookupByLibrary.simpleMessage("深色"),
    "settingsThemeLight": MessageLookupByLibrary.simpleMessage("淺色"),
    "settingsThemeSystem": MessageLookupByLibrary.simpleMessage("跟隨系統"),
    "settingsWebAuthnApplet": MessageLookupByLibrary.simpleMessage("WebAuthn"),
    "settingsWebAuthnSm2Support": MessageLookupByLibrary.simpleMessage(
      "WebAuthn SM2",
    ),
    "settingsWebUSB": MessageLookupByLibrary.simpleMessage("插入時顯示 WebUSB 提示"),
    "slotDisable": m33,
    "slotReplace": m34,
    "slotTitle": m35,
    "slotWarning": m36,
    "sm2AlgorithmId": MessageLookupByLibrary.simpleMessage("演算法 ID"),
    "sm2ConfigWarning": MessageLookupByLibrary.simpleMessage(
      "請謹慎修改 SM2 設定，不正確的設定可能影響 WebAuthn 驗證。",
    ),
    "sm2CurveId": MessageLookupByLibrary.simpleMessage("曲線 ID"),
    "sm2ReservedId": MessageLookupByLibrary.simpleMessage(
      "此 ID 已被其他演算法或曲線使用，請換一個值。",
    ),
    "soundCredit": MessageLookupByLibrary.simpleMessage(
      "NFC 互動音效由 Summer Xu 製作。",
    ),
    "storageFull": MessageLookupByLibrary.simpleMessage("CanoKey 儲存空間不足"),
    "successfullyChanged": MessageLookupByLibrary.simpleMessage("修改成功"),
    "taskNdef": MessageLookupByLibrary.simpleMessage("讀取和寫入 NFC 標籤"),
    "taskOpenPgp": MessageLookupByLibrary.simpleMessage("管理簽章、解密和驗證金鑰"),
    "taskOtp": MessageLookupByLibrary.simpleMessage("檢視和複製一次性密碼"),
    "taskPass": MessageLookupByLibrary.simpleMessage("設定短按和長按輸出"),
    "taskPiv": MessageLookupByLibrary.simpleMessage("管理憑證和金鑰槽位"),
    "taskWebAuthn": MessageLookupByLibrary.simpleMessage("管理通行密鑰與驗證器 PIN"),
    "useOriginalCard": MessageLookupByLibrary.simpleMessage(
      "偵測到另一把 CanoKey，操作已中止。請換回原來的 CanoKey 後重試。",
    ),
    "validationAtLeastCharacters": m37,
    "validationAtMostCharacters": m38,
    "validationExactLength": m39,
    "validationHexString": MessageLookupByLibrary.simpleMessage("請輸入十六進位字串"),
    "validationNumber": MessageLookupByLibrary.simpleMessage("請輸入整數。"),
    "validationNumberMax": m40,
    "validationNumberMin": m41,
    "viewUserId": MessageLookupByLibrary.simpleMessage("檢視使用者 ID"),
    "waitingToRead": MessageLookupByLibrary.simpleMessage("等候讀取"),
    "warning": MessageLookupByLibrary.simpleMessage("警告"),
    "webAuthnCredentials": MessageLookupByLibrary.simpleMessage("WebAuthn 憑證"),
    "webAuthnDescription": MessageLookupByLibrary.simpleMessage(
      "管理儲存在 CanoKey 中的 WebAuthn 登入憑證。",
    ),
    "webAuthnMissingCredentials": MessageLookupByLibrary.simpleMessage(
      "為什麼看不到我的憑證？",
    ),
    "webAuthnMissingCredentialsExplanation":
        MessageLookupByLibrary.simpleMessage(
          "這裡只顯示 CanoKey 能直接列出的登入憑證。有些憑證需要網站發起登入才能辨識，無法在這裡列出，但仍可用於登入。",
        ),
    "webAuthnSearch": MessageLookupByLibrary.simpleMessage("搜尋 WebAuthn 憑證…"),
    "webCredentialId": MessageLookupByLibrary.simpleMessage("憑證 ID"),
    "webDeleteWarning": MessageLookupByLibrary.simpleMessage(
      "此操作無法復原。請確認還有其他方式登入該網站。",
    ),
    "webPollCanoKeyPrompt": MessageLookupByLibrary.simpleMessage(
      "插入 CanoKey，然後點選「讀取裝置」。如果瀏覽器顯示清單，請選擇 CanoKey。",
    ),
    "webauthnAlwaysUv": MessageLookupByLibrary.simpleMessage("一律要求使用者驗證"),
    "webauthnAlwaysUvDescription": MessageLookupByLibrary.simpleMessage(
      "啟用後，每次 WebAuthn 登入都需要驗證 PIN。啟用後亦會停用 CanoKey 的舊式 U2F 介面。",
    ),
    "webauthnAlwaysUvTogglePrompt": MessageLookupByLibrary.simpleMessage(
      "切換「一律要求使用者驗證」？此變更會持久生效，並套用於 CanoKey 上的所有憑證。",
    ),
    "webauthnAuthenticatorSettings": MessageLookupByLibrary.simpleMessage(
      "驗證器設定",
    ),
    "webauthnChangePinFailed": MessageLookupByLibrary.simpleMessage(
      "無法修改 WebAuthn PIN，請重新讀取 CanoKey 後再試一次。",
    ),
    "webauthnClientPinNotSupported": MessageLookupByLibrary.simpleMessage(
      "此 CanoKey 不支援設定 WebAuthn PIN。",
    ),
    "webauthnConfigRefreshFailed": MessageLookupByLibrary.simpleMessage(
      "設定已儲存，但無法重新整理狀態。請重新讀取 CanoKey。",
    ),
    "webauthnDangerZone": MessageLookupByLibrary.simpleMessage("危險操作"),
    "webauthnDelete": m42,
    "webauthnForcePinChange": MessageLookupByLibrary.simpleMessage(
      "套用後強制變更 PIN",
    ),
    "webauthnInputPinPrompt": MessageLookupByLibrary.simpleMessage(
      "請輸入您的 WebAuthn PIN。",
    ),
    "webauthnInputPinTitle": MessageLookupByLibrary.simpleMessage(
      "解鎖 WebAuthn",
    ),
    "webauthnLongTouchEnablePrompt": MessageLookupByLibrary.simpleMessage(
      "啟用重置長按確認？此操作無法復原。",
    ),
    "webauthnLongTouchWarning": MessageLookupByLibrary.simpleMessage(
      "啟用後，重置 WebAuthn 需要長按觸摸 CanoKey 30 秒。此設定無法復原，只有重置 WebAuthn 才能清除。",
    ),
    "webauthnMinPinLength": MessageLookupByLibrary.simpleMessage("最短 PIN 長度"),
    "webauthnMinPinLengthHint": m43,
    "webauthnPinAuthBlocked": MessageLookupByLibrary.simpleMessage(
      "WebAuthn PIN 已暫時鎖定。請重新插拔 CanoKey 後再試一次。",
    ),
    "webauthnPinBlocked": MessageLookupByLibrary.simpleMessage(
      "WebAuthn PIN 已鎖定，需要重置 WebAuthn 才能繼續使用。重置會刪除所有 WebAuthn 憑證。",
    ),
    "webauthnPinEncodingError": MessageLookupByLibrary.simpleMessage(
      "PIN 最多為 63 個 UTF-8 位元組，且不能包含空字元。",
    ),
    "webauthnPinPolicy": MessageLookupByLibrary.simpleMessage("PIN 原則"),
    "webauthnPinPolicyViolation": MessageLookupByLibrary.simpleMessage(
      "CanoKey 拒絕了此變更：最短 PIN 長度只能調大、不能調小。",
    ),
    "webauthnPinRequired": MessageLookupByLibrary.simpleMessage(
      "請先重新整理頁面並輸入 WebAuthn PIN，再重試此操作。",
    ),
    "webauthnSetPinFailed": MessageLookupByLibrary.simpleMessage(
      "無法設定 WebAuthn PIN，請重新讀取 CanoKey 後再試一次。",
    ),
    "webauthnSetPinPrompt": m44,
    "webauthnSetPinTitle": MessageLookupByLibrary.simpleMessage(
      "設定 WebAuthn PIN",
    ),
    "webauthnUserVerification": MessageLookupByLibrary.simpleMessage("使用者驗證"),
  };
}
