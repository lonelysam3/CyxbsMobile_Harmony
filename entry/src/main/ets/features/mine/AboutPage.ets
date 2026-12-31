import { common, Want } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { ApiConfig, WebsiteUrls } from '../../core/config/ApiConfig';
import {
  M3Card,
  M3CardVariant,
  M3TopAppBar
} from '../../core/components/M3Components';
import { PreferencesStore } from '../../core/storage/PreferencesStore';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Shapes,
  ThemeManager
} from '../../core/theme/M3Theme';

const UPSTREAM_REPO_URL: string = 'https://github.com/RedrockMobile/CyxbsMobile';

interface AboutLinkItem {
  title: string;
  subtitle: string;
  url: string;
}

const ABOUT_LINKS: AboutLinkItem[] = [
  {
    title: 'HarmonyOS 开源仓库',
    subtitle: 'CyxbsMobile_Harmony',
    url: WebsiteUrls.GITHUB_REPO_URL
  },
  {
    title: '上游项目 (CyxbsMobile)',
    subtitle: 'RedrockMobile/CyxbsMobile',
    url: UPSTREAM_REPO_URL
  },
  {
    title: '红岩网校官网',
    subtitle: WebsiteUrls.ABOUT_US_WEBSITE,
    url: WebsiteUrls.ABOUT_US_WEBSITE
  },
  {
    title: '用户协议',
    subtitle: '查看服务条款',
    url: WebsiteUrls.USER_AGREEMENT_URL
  },
  {
    title: '隐私政策',
    subtitle: '了解信息保护说明',
    url: WebsiteUrls.PRIVACY_POLICY_URL
  }
];

/**
 * 关于掌上重邮页面
 */
@Component
export struct AboutPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  private devTapCount: number = 0;

  private handleBrandCardTap(): void {
    this.devTapCount++;
    if (this.devTapCount >= 5) {
      this.devTapCount = 0;
      const current: boolean = PreferencesStore.getInstance().getBoolean(AppStorageKeys.DEV_OPTIONS_ENABLED, false);
      const next: boolean = !current;
      PreferencesStore.getInstance().putBoolean(AppStorageKeys.DEV_OPTIONS_ENABLED, next);
      AppStorage.setOrCreate<boolean>(AppStorageKeys.DEV_OPTIONS_ENABLED, next);
      if (!next) {
        ApiConfig.setDevEnv(false);
      }
      this.showToast(next ? '已开启开发者选项' : '已关闭开发者选项');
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

  @Builder
  private LinkRow(item: AboutLinkItem, showDivider: boolean): void {
    Column() {
      Row({ space: 12 }) {
        Column({ space: 2 }) {
          Text(item.title)
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.colors().onSurface)
          Text(item.subtitle)
            .fontSize(12)
            .fontColor(this.colors().onSurfaceVariant)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text('›')
          .fontSize(18)
          .fontColor(this.colors().outline)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        this.openExternalUrl(item.url);
      })

      if (showDivider) {
        Divider()
          .color(this.colors().outlineVariant)
          .strokeWidth(0.5)
          .margin({ left: 16, right: 16 })
      }
    }
    .width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '关于掌上重邮',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          }
        })

        Scroll() {
          Column({ space: 14 }) {
            // 品牌信息卡片（连点 5 次切换隐藏开发者选项）
            M3Card({
              variant: M3CardVariant.FILLED,
              onCardClick: () => {
                this.handleBrandCardTap();
              }
            }) {
              Row({ space: 14 }) {
                Image($r('app.media.layered_icon'))
                  .width(64)
                  .height(64)
                  .borderRadius(M3Shapes.large)
                  .objectFit(ImageFit.Cover)

                Column({ space: 4 }) {
                  Text('掌上重邮')
                    .fontSize(19)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.colors().onSurface)
                  Text('v1.0.0 · Material HarmonyOS')
                    .fontSize(12.5)
                    .fontColor(this.colors().primary)
                  Text('重庆邮电大学校园生活助手')
                    .fontSize(12)
                    .fontColor(this.colors().onSurfaceVariant)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }

            // 相关链接
            M3Card({ variant: M3CardVariant.ELEVATED, cardPadding: 4 }) {
              Column() {
                ForEach(ABOUT_LINKS, (item: AboutLinkItem, index: number) => {
                  this.LinkRow(item, index < ABOUT_LINKS.length - 1)
                }, (item: AboutLinkItem) => item.title)
              }
              .width('100%')
            }

            Text('HarmonyOS移植：LonelySam3')
              .fontSize(12)
              .fontColor(this.colors().outline)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 12 })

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
