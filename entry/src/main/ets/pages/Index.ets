import { common, Want } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { AppShell } from '../app/AppShell';
import {
  M3Card,
  M3CardVariant,
  M3FilledButton,
  M3TonalButton
} from '../core/components/M3Components';
import { WebsiteUrls } from '../core/config/ApiConfig';
import { PreferencesStore } from '../core/storage/PreferencesStore';
import {
  AppStorageKeys,
  M3ColorScheme,
  ThemeManager
} from '../core/theme/M3Theme';

@Entry
@Component
struct Index {
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.PRIVACY_ACCEPTED) privacyAccepted: boolean = false;
  @StorageProp(AppStorageKeys.STATUS_BAR_HEIGHT) statusBarHeight: number = 0;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  @State contentOpacity: number = 0.0;

  private fadeInTimerId: number = -1;

  aboutToAppear(): void {
    this.fadeInTimerId = setTimeout(() => {
      try {
        this.getUIContext().animateTo(
          {
            duration: 280,
            curve: Curve.EaseOut
          },
          () => {
            this.contentOpacity = 1.0;
          }
        );
      } catch (_err) {
        this.contentOpacity = 1.0;
      }
    }, 16);
  }

  aboutToDisappear(): void {
    if (this.fadeInTimerId !== -1) {
      clearTimeout(this.fadeInTimerId);
      this.fadeInTimerId = -1;
    }
  }

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (_err) {
      // 忽略提示框异常
    }
  }

  private copyUrlFallback(url: string): void {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
      pasteboard.getSystemPasteboard().setDataSync(data);
      this.showToast('已复制链接');
    } catch (_err) {
      this.showToast('无法打开链接');
    }
  }

  private openExternalUrl(url: string): void {
    try {
      const context: common.UIAbilityContext | undefined =
        this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      if (context === undefined) {
        this.copyUrlFallback(url);
        return;
      }
      const want: Want = {
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: url
      };
      context.startAbility(want).catch(() => {
        this.copyUrlFallback(url);
      });
    } catch (_err) {
      this.copyUrlFallback(url);
    }
  }

  private handleAcceptPrivacy(): void {
    PreferencesStore.getInstance().putBoolean(AppStorageKeys.PRIVACY_ACCEPTED, true);
    AppStorage.setOrCreate<boolean>(AppStorageKeys.PRIVACY_ACCEPTED, true);
  }

  private handleDeclinePrivacy(): void {
    try {
      const context: common.UIAbilityContext | undefined =
        this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      if (context !== undefined) {
        context.terminateSelf().catch(() => {
        });
      }
    } catch (_err) {
      // 忽略退出异常
    }
  }

  @Builder
  private PrivacyConsentView(): void {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        Blank().height(this.statusBarHeight)

        Column() {
          M3Card({ variant: M3CardVariant.ELEVATED, cardPadding: 20 }) {
            Column({ space: 14 }) {
              Text('服务协议与隐私保护')
                .fontSize(19)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.colors().onSurface)
                .width('100%')

              Text('欢迎使用掌上重邮！在您开始使用前，请仔细阅读并了解以下说明：')
                .fontSize(13.5)
                .fontColor(this.colors().onSurface)
                .lineHeight(20)
                .width('100%')

              Column({ space: 6 }) {
                Text('• 网络权限仅用于课表、空教室、校历、校园地图等校园服务查询；')
                  .fontSize(12.5)
                  .fontColor(this.colors().onSurfaceVariant)
                  .lineHeight(19)
                  .width('100%')
                Text('• 上传头像通过系统相册选择器由您主动选择图片；')
                  .fontSize(12.5)
                  .fontColor(this.colors().onSurfaceVariant)
                  .lineHeight(19)
                  .width('100%')
                Text('• 课表与地图缓存仅保存在本地，您可随时在「设置」中清理。')
                  .fontSize(12.5)
                  .fontColor(this.colors().onSurfaceVariant)
                  .lineHeight(19)
                  .width('100%')
              }
              .width('100%')

              Row({ space: 2 }) {
                Text('详情请查阅 ')
                  .fontSize(12.5)
                  .fontColor(this.colors().onSurfaceVariant)
                Text('《用户协议》')
                  .fontSize(12.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().primary)
                  .onClick(() => {
                    this.openExternalUrl(WebsiteUrls.USER_AGREEMENT_URL);
                  })
                Text(' 与 ')
                  .fontSize(12.5)
                  .fontColor(this.colors().onSurfaceVariant)
                Text('《隐私政策》')
                  .fontSize(12.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().primary)
                  .onClick(() => {
                    this.openExternalUrl(WebsiteUrls.PRIVACY_POLICY_URL);
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Column({ space: 10 }) {
                M3FilledButton({
                  label: '同意并继续',
                  onPressed: () => {
                    this.handleAcceptPrivacy();
                  }
                })
                M3TonalButton({
                  label: '不同意并退出',
                  buttonWidth: '100%',
                  onPressed: () => {
                    this.handleDeclinePrivacy();
                  }
                })
              }
              .width('100%')
              .margin({ top: 4 })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: 340 })
        .padding({ left: 20, right: 20 })

        Blank().height(this.navBarHeight)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.isDark ? '#CC000000' : '#40000000')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        if (this.privacyAccepted) {
          AppShell()
        } else {
          this.PrivacyConsentView()
        }
      }
      .width('100%')
      .height('100%')
      .opacity(this.contentOpacity)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().background)
  }
}
