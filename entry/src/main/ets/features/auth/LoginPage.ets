import { common, Want } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import {
  M3Card,
  M3CardVariant,
  M3FilledButton,
  M3TonalButton,
  M3TopAppBar
} from '../../core/components/M3Components';
import { ApiConfig, WebsiteUrls } from '../../core/config/ApiConfig';
import { TokenManager } from '../../core/network/TokenManager';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Shapes,
  ThemeManager
} from '../../core/theme/M3Theme';
import { AuthRepository } from './AuthRepository';

/**
 * Material Design 3 登录页面
 */
@Component
export struct LoginPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  @State stuNum: string = '';
  @State password: string = '';
  @State agreed: boolean = false;
  @State isSubmitting: boolean = false;
  @State errorMessage: string = '';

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

  private async handleLogin(): Promise<void> {
    this.errorMessage = '';
    const trimmedStuNum: string = this.stuNum.trim();
    const trimmedPwd: string = this.password.trim();

    if (!this.agreed) {
      this.errorMessage = '请先阅读并同意用户协议与隐私政策';
      return;
    }
    if (trimmedStuNum.length === 0) {
      this.errorMessage = '请输入学号';
      return;
    }
    if (trimmedPwd.length < 6) {
      this.errorMessage = '请输入至少 6 位密码（身份证后六位或统一认证密码）';
      return;
    }

    this.isSubmitting = true;
    try {
      await AuthRepository.getInstance().login(trimmedStuNum, trimmedPwd);
      this.showToast('登录成功');
      this.pageStack.pop();
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : '登录失败，请重试';
    } finally {
      this.isSubmitting = false;
    }
  }

  private handleTouristMode(): void {
    if (!this.agreed) {
      this.errorMessage = '请先阅读并同意用户协议与隐私政策';
      return;
    }
    TokenManager.getInstance().enterTouristMode();
    this.showToast('已进入游客模式');
    this.pageStack.pop();
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '登录',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          }
        })

        Scroll() {
          Column({ space: 20 }) {
            // 品牌头部
            Column({ space: 10 }) {
              Image($r('app.media.layered_icon'))
                .width(72)
                .height(72)
                .borderRadius(M3Shapes.large)
                .objectFit(ImageFit.Cover)

              Text('掌上重邮')
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.colors().onSurface)

              Text(ApiConfig.isDevEnv ? '使用红岩统一账号登录 · 测试环境' : '使用红岩统一账号登录')
                .fontSize(13)
                .fontColor(this.colors().onSurfaceVariant)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
            .margin({ top: 12, bottom: 4 })

            // 输入表单卡片
            M3Card({ variant: M3CardVariant.ELEVATED, cardPadding: 20 }) {
              Column({ space: 16 }) {
                Column({ space: 6 }) {
                  Text('学号')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.colors().onSurfaceVariant)
                  TextInput({ placeholder: '请输入 10 位学号', text: this.stuNum })
                    .type(InputType.Number)
                    .maxLength(16)
                    .height(48)
                    .borderRadius(M3Shapes.medium)
                    .backgroundColor(this.colors().surfaceContainerHigh)
                    .fontColor(this.colors().onSurface)
                    .placeholderColor(this.colors().outline)
                    .padding({ left: 14, right: 14 })
                    .onChange((val: string) => {
                      this.stuNum = val;
                    })
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)

                Column({ space: 6 }) {
                  Text('密码')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.colors().onSurfaceVariant)
                  TextInput({ placeholder: '身份证后六位 / 统一认证密码', text: this.password })
                    .type(InputType.Password)
                    .height(48)
                    .borderRadius(M3Shapes.medium)
                    .backgroundColor(this.colors().surfaceContainerHigh)
                    .fontColor(this.colors().onSurface)
                    .placeholderColor(this.colors().outline)
                    .padding({ left: 14, right: 14 })
                    .onChange((val: string) => {
                      this.password = val;
                    })
                    .onSubmit(() => {
                      this.handleLogin();
                    })
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)

                // 协议勾选
                Row({ space: 6 }) {
                  Checkbox({ name: 'agreement' })
                    .select(this.agreed)
                    .selectedColor(this.colors().primary)
                    .onChange((checked: boolean) => {
                      this.agreed = checked;
                    })
                  Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
                    Text('我已阅读并同意')
                      .fontSize(12)
                      .fontColor(this.colors().onSurfaceVariant)
                      .onClick(() => {
                        this.agreed = !this.agreed;
                      })
                    Text('《用户协议》')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().primary)
                      .onClick(() => {
                        this.openExternalUrl(WebsiteUrls.USER_AGREEMENT_URL);
                      })
                    Text('与')
                      .fontSize(12)
                      .fontColor(this.colors().onSurfaceVariant)
                      .onClick(() => {
                        this.agreed = !this.agreed;
                      })
                    Text('《隐私政策》')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().primary)
                      .onClick(() => {
                        this.openExternalUrl(WebsiteUrls.PRIVACY_POLICY_URL);
                      })
                  }
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                // 错误提示条
                if (this.errorMessage.length > 0) {
                  Row() {
                    Text(this.errorMessage)
                      .fontSize(13)
                      .fontColor(this.colors().onErrorContainer)
                      .layoutWeight(1)
                  }
                  .width('100%')
                  .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                  .borderRadius(M3Shapes.medium)
                  .backgroundColor(this.colors().errorContainer)
                }

                M3FilledButton({
                  label: this.isSubmitting ? '正在加载' : '登录',
                  isLoading: this.isSubmitting,
                  onPressed: () => {
                    this.handleLogin();
                  }
                })
                  .margin({ top: 4 })

                M3TonalButton({
                  label: '游客模式浏览',
                  buttonWidth: '100%',
                  onPressed: () => {
                    this.handleTouristMode();
                  }
                })
              }
              .width('100%')
            }

            Blank().height(this.navBarHeight + 16)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8 })
        }
        .width('100%')
        .align(Alignment.TopStart)
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
  }
}
