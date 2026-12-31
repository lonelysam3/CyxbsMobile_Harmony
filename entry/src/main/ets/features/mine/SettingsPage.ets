import { ApiConfig } from '../../core/config/ApiConfig';
import {
  M3Card,
  M3CardVariant,
  M3TonalButton,
  M3TopAppBar
} from '../../core/components/M3Components';
import { TokenManager } from '../../core/network/TokenManager';
import {
  AppStorageKeys,
  M3ColorScheme,
  ThemeManager
} from '../../core/theme/M3Theme';
import { CalendarRepository } from '../calendar/CalendarRepository';
import { CourseRepository } from '../course/CourseRepository';
import { MapRepository } from '../map/MapRepository';

/**
 * 设置页面（外观主题、接口环境切换、本地缓存清理）
 */
@Component
export struct SettingsPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;
  @StorageProp(AppStorageKeys.DEV_OPTIONS_ENABLED) devOptionsEnabled: boolean = false;

  @State isDevEnv: boolean = false;
  @State currentBaseUrl: string = '';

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

  aboutToAppear(): void {
    this.isDevEnv = ApiConfig.isDevEnv;
    this.currentBaseUrl = ApiConfig.getBaseUrl();
  }

  private handleToggleEnv(isOn: boolean): void {
    ApiConfig.setDevEnv(isOn);
    this.isDevEnv = isOn;
    this.currentBaseUrl = ApiConfig.getBaseUrl();
    this.showToast(isOn ? '已切换至测试环境' : '已切换至生产环境');
  }

  private handleClearCacheConfirm(): void {
    try {
      this.getUIContext().showAlertDialog({
        title: '清理本地缓存',
        message: '将清理本地课表缓存、校历缓存与校园地图底图缓存，不影响当前登录状态。',
        primaryButton: {
          value: '取消',
          action: () => {
          }
        },
        secondaryButton: {
          value: '确定清理',
          fontColor: this.colors().error,
          action: () => {
            const stuNum: string = TokenManager.getInstance().getStuNum();
            CourseRepository.getInstance().clearCachedCourses(stuNum);
            CalendarRepository.getInstance().clearCache();
            MapRepository.getInstance().clearCache();
            this.showToast('本地缓存已清理');
          }
        }
      });
    } catch (_err) {
      const stuNum: string = TokenManager.getInstance().getStuNum();
      CourseRepository.getInstance().clearCachedCourses(stuNum);
      CalendarRepository.getInstance().clearCache();
      MapRepository.getInstance().clearCache();
      this.showToast('本地缓存已清理');
    }
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '设置',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          }
        })

        Scroll() {
          Column({ space: 14 }) {
            // 接口环境（默认隐藏，在关于页连点品牌卡片 5 次开启）
            if (this.devOptionsEnabled) {
              M3Card({ variant: M3CardVariant.ELEVATED }) {
                Row({ space: 12 }) {
                  Column({ space: 4 }) {
                    Text('开发测试环境')
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().onSurface)
                    Text(this.currentBaseUrl)
                      .fontSize(12)
                      .fontColor(this.colors().onSurfaceVariant)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Toggle({ type: ToggleType.Switch, isOn: this.isDevEnv })
                    .selectedColor(this.colors().primary)
                    .onChange((isOn: boolean) => {
                      this.handleToggleEnv(isOn);
                    })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
            }

            // 存储与缓存
            M3Card({ variant: M3CardVariant.ELEVATED }) {
              Column({ space: 10 }) {
                Text('存储与缓存')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onSurface)
                  .width('100%')
                Text('包含本地课表缓存、校历图片元数据缓存及校园手绘地图底图缓存。')
                  .fontSize(12.5)
                  .fontColor(this.colors().onSurfaceVariant)
                  .width('100%')
                Row() {
                  M3TonalButton({
                    label: '清理本地缓存',
                    onPressed: () => {
                      this.handleClearCacheConfirm();
                    }
                  })
                }
                .width('100%')
                .margin({ top: 2 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            Blank().height(this.navBarHeight + 16)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 24 })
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
