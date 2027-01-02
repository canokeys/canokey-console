# Console 的设备识别与功能开关

Console 通过 [libcanokey v0.3.0](https://github.com/canokeys/libcanokey/blob/v0.3.0/docs/design/api-design.md#device-compatibility-matrix) 读取 Admin 型号、固件版本和序列号。型号决定硬件上限，固件决定可用命令和配置格式。PIV 和 OpenPGP 还要检查当前连接的访问权限。

| 能力 | Dev | Nano | Canary | Air |
| --- | --- | --- | --- | --- |
| 用途 | 开发诊断 | 正式产品 | 正式产品 | 正式产品 |
| 连接方式 | USB | USB | USB 和 NFC | NFC |
| NFC 总开关 | 无 | 无 | 有 | 无 |
| NFC Tag、NDEF | 无 | 无 | 有 | 有 |
| Pass、键盘输出、WebUSB | 按固件 | 有 | 有 | 无 |
| 实体触摸、LED | 有 | 有 | 有 | 无 |
| PIV、OpenPGP 访问权限 | USB | USB | USB 和 NFC 分别控制 | NFC |
| Applet 开关最大可写掩码 | `0x2B` | `0x2B` | `0x3F` | `0x34` |

Air 支持 WebAuthn 和在 Console 内计算、显示 OTP。关闭 NFC Tag 只影响 NDEF，仍可通过 NFC 管理其他应用。Dev 的实际功能取决于开发固件。

## 识别与兼容

- 协议库使用 Admin 命令 `00 31 01 00 00` 返回的完整名称识别产品，允许带 `CanoKey ` 前缀。Console 还对旧名称 `CanoKey Card` 应用 Air 的硬件限制，保留原始名称用于显示。
- 旧型号与未知型号沿用协议库对既有命令的固件兼容规则。型号缺失时显示“未识别型号”。序列号用于核对设备身份和匹配凭据缓存，读卡器名和序列号均不参与型号识别。
- [会话](../lib/helper/utils/card_session.dart) 将介质和设备能力绑定到当前连接。切换读卡器、移卡或换卡后重新识别。侧栏按最近识别的设备显示入口，操作前使用当前会话的能力做检查。
- 整机恢复出厂要求协议库明确支持。USB 直连保留 CanoKey Pigeon 的兼容路径。NFC 仅允许明确识别为 Air 的 4.0.x 固件，排除 Canary 和旧型号名 CanoKey Card。Air 的管理员 PIN 必须已经锁定，移出感应区后重新贴卡，须在上电后 120 秒内使用一次性在场确认。各应用的单独重置受各自能力和 Admin 认证限制。

## 介质与配置

每次启动默认自动连接。手动选择的读卡器只在本次运行中生效。

直连 CCID 和 WebUSB 使用 USB 权限。手机内置 NFC 和外接 PC/SC 非接触读卡器使用 NFC 权限，包括通过 USB 接入的读卡器。

- WebAuthn 在 NFC 上只选择标准 AID `A0000006472F0001`。USB 上先选择 `F043414E4F464944`，仅当 SELECT 返回 `6A82` 时尝试标准 AID。
- [Applet 开关](../lib/helper/utils/applet_switches.dart) 在 v5 配置至少有 6 字节且协议库提供可写位时使用 `config[5]`。从低位到高位依次为 Pass、OpenPGP USB、OpenPGP NFC、PIV USB、PIV NFC、WebAuthn。开关当前关闭时仍可在设置中重新启用。保存时只提交变更位，由协议库合并设备配置，保留其他位。
- PIV 4.0 的算法 ID 配置为 16 字节。目录与单槽按设备映射显示已有密钥，关闭扩展后仍可识别，但不能使用扩展算法。“生成密钥”在普通槽和退休槽均提供设备支持的算法。开启扩展且映射完整时共 18 种，关闭扩展后只提供 P-256、P-384 和 RSA 2048。Ed448 和 ML-DSA-87 支持签名、验签和 CSR，X25519 和 X448 支持密钥协商，ML-KEM-1024 支持解封装。ML-DSA-87 自签证书超过单槽 6568 字节的限制，只能导出，原证书保留。映射不完整时禁用编辑及依赖映射的算法。
