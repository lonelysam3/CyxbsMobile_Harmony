import { WebsiteUrls } from '../core/config/ApiConfig';
import {
  M3Card,
  M3CardVariant,
  M3EmptyState,
  M3FilledButton,
  M3FilterChip,
  M3TonalButton,
  M3TopAppBar
} from '../core/components/M3Components';
import { UserInfo } from '../core/network/ApiModels';
import { TokenManager } from '../core/network/TokenManager';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Shapes,
  M3ThemeMode,
  ThemeManager
} from '../core/theme/M3Theme';
import { LoginPage } from '../features/auth/LoginPage';
import { CalendarPage } from '../features/calendar/CalendarPage';
import { ClassmateCoursePage } from '../features/classmate/ClassmateCoursePage';
import { CourseTabPage } from '../features/course/CourseTabPage';
import { EmptyRoomPage } from '../features/emptyroom/EmptyRoomPage';
import { CampusMapPage } from '../features/map/CampusMapPage';
import { Routes } from './Routes';

interface DrawerMenuItem {
  title: string;
  symbol: string;
  route: string;
  isPrimary?: boolean;
}

const CAMPUS_SERVICE_ITEMS: DrawerMenuItem[] = [
  { title: '同学课表', symbol: '◎', route: Routes.CLASSMATE_COURSE },
  { title: '空教室', symbol: '□', route: Routes.EMPTY_ROOM },
  { title: '校历', symbol: '▤', route: Routes.CALENDAR },
  { title: '校园地图', symbol: '◈', route: Routes.CAMPUS_MAP }
];

const ACCOUNT_SETTING_ITEMS: DrawerMenuItem[] = [
  { title: '个人中心', symbol: '○', route: Routes.MINE },
  { title: '设置', symbol: '⚙', route: Routes.SETTINGS },
  { title: '关于掌上重邮', symbol: 'i', route: Routes.ABOUT }
];

/**
 * 经典左侧抽屉主壳（参考 legacy Android DrawerLayout，升级为 Material Design 3 Modal Navigation Drawer）
 * - 首屏纯享个人课表
 * - 全部扩展功能（同学课表、空教室、校历、校园地图、个人中心、设置、关于）收纳于左侧抽屉
 */
@Component
export struct AppShell {
  @State isDrawerOpen: boolean = false;
  @Provide('pageStack') pageStack: NavPathStack = new NavPathStack();

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.THEME_MODE) themeMode: string = M3ThemeMode.SYSTEM;
  @StorageProp(AppStorageKeys.STATUS_BAR_HEIGHT) statusBarHeight: number = 0;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;
  @StorageProp(AppStorageKeys.AUTH_LOGGED_IN) isLoggedIn: boolean = false;
  @StorageProp(AppStorageKeys.AUTH_STU_NUM) stuNum: string = '';
  @StorageProp(AppStorageKeys.AUTH_USER_NAME) userName: string = '';
  @StorageProp(AppStorageKeys.AUTH_USER_AVATAR) userAvatar: string = '';

  private displayUserName(): string {
    return this.userName.length > 0 ? this.userName : this.stuNum;
  }

  private drawerHeaderTextColor(): string {
    return this.isDark
      ? this.colors().onPrimaryContainer
      : this.colors().onPrimary;
  }

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  private openDrawer(): void {
    animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.isDrawerOpen = true;
    });
  }

  private closeDrawer(): void {
    animateTo({ duration: 180, curve: Curve.EaseIn }, () => {
      this.isDrawerOpen = false;
    });
  }

  private navigateFromDrawer(route: string): void {
    this.closeDrawer();
    this.pageStack.pushPathByName(route, null);
  }

  @Builder
  private DrawerSectionTitle(title: string): void {
    Text(title)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.colors().onSurfaceVariant)
      .width('100%')
      .padding({ left: 28, right: 20, top: 14, bottom: 6 })
  }

  @Builder
  private DrawerItemRow(
    symbol: string,
    title: string,
    isActive: boolean,
    onItemClick: () => void
  ): void {
    Row({ space: 14 }) {
      Text(symbol)
        .fontSize(18)
        .width(24)
        .textAlign(TextAlign.Center)
        .fontColor(
          isActive
            ? this.colors().onSecondaryContainer
            : this.colors().onSurfaceVariant
        )
      Text(title)
        .fontSize(14)
        .fontWeight(isActive ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(
          isActive
            ? this.colors().onSecondaryContainer
            : this.colors().onSurface
        )
        .layoutWeight(1)
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .borderRadius(M3Shapes.full)
    .backgroundColor(
      isActive
        ? this.colors().secondaryContainer
        : Color.Transparent
    )
    .onClick(onItemClick)
  }

  @Builder
  private DrawerPanel(): void {
    Column() {
      // 抽屉头部（延续 legacy head_navigation 蓝底用户信息卡片风格）
      Column({ space: 10 }) {
        Blank().height(this.statusBarHeight)

        Row({ space: 14 }) {
          Image(
            this.isLoggedIn && this.userAvatar.length > 0
              ? this.userAvatar
              : $r('app.media.default_avatar')
          )
            .alt($r('app.media.default_avatar'))
            .width(56)
            .height(56)
            .borderRadius(M3Shapes.full)
            .objectFit(ImageFit.Cover)
            .border({ width: 2, color: '#40FFFFFF' })

          Column({ space: 4 }) {
            Text(this.isLoggedIn ? this.displayUserName() : '点击登录掌上重邮')
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.drawerHeaderTextColor())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.isLoggedIn ? this.stuNum : '红岩统一账号登录')
              .fontSize(12)
              .fontColor(this.drawerHeaderTextColor())
              .opacity(0.85)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 18, bottom: 20 })
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .backgroundColor(this.isDark ? this.colors().primaryContainer : this.colors().primary)
      .onClick(() => {
        if (!this.isLoggedIn) {
          this.navigateFromDrawer(Routes.LOGIN);
        }
      })

      // 抽屉菜单列表
      Scroll() {
        Column({ space: 2 }) {
          this.DrawerSectionTitle('主功能')
          Column() {
            this.DrawerItemRow('▦', '课表', true, () => {
              this.closeDrawer();
            })
          }
          .padding({ left: 12, right: 12 })

          Divider()
            .color(this.colors().outlineVariant)
            .strokeWidth(0.5)
            .margin({ left: 24, right: 24, top: 10, bottom: 2 })

          this.DrawerSectionTitle('校园服务')
          Column({ space: 2 }) {
            ForEach(CAMPUS_SERVICE_ITEMS, (item: DrawerMenuItem) => {
              this.DrawerItemRow(item.symbol, item.title, false, () => {
                this.navigateFromDrawer(item.route);
              })
            }, (item: DrawerMenuItem) => item.route)
          }
          .padding({ left: 12, right: 12 })

          Divider()
            .color(this.colors().outlineVariant)
            .strokeWidth(0.5)
            .margin({ left: 24, right: 24, top: 10, bottom: 2 })

          this.DrawerSectionTitle('个人与设置')
          Column({ space: 2 }) {
            ForEach(ACCOUNT_SETTING_ITEMS, (item: DrawerMenuItem) => {
              this.DrawerItemRow(item.symbol, item.title, false, () => {
                this.navigateFromDrawer(item.route);
              })
            }, (item: DrawerMenuItem) => item.route)
          }
          .padding({ left: 12, right: 12 })
        }
        .padding({ bottom: 16 })
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)

      // 底部快捷主题切换
      Divider()
        .color(this.colors().outlineVariant)
        .strokeWidth(0.5)
      Column({ space: 8 }) {
        Text('外观主题')
          .fontSize(12)
          .fontColor(this.colors().onSurfaceVariant)
          .width('100%')
        Row({ space: 6 }) {
          M3FilterChip({
            label: '系统',
            selected: this.themeMode === M3ThemeMode.SYSTEM,
            onToggle: () => {
              ThemeManager.setThemeMode(M3ThemeMode.SYSTEM);
            }
          })
          M3FilterChip({
            label: '浅色',
            selected: this.themeMode === M3ThemeMode.LIGHT,
            onToggle: () => {
              ThemeManager.setThemeMode(M3ThemeMode.LIGHT);
            }
          })
          M3FilterChip({
            label: '深色',
            selected: this.themeMode === M3ThemeMode.DARK,
            onToggle: () => {
              ThemeManager.setThemeMode(M3ThemeMode.DARK);
            }
          })
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 14 + this.navBarHeight })
    }
    .width(296)
    .height('100%')
    .backgroundColor(this.colors().surfaceContainerLow)
    .borderRadius({ topRight: M3Shapes.large, bottomRight: M3Shapes.large })
    .clip(true)
    .shadow({ radius: 24, color: '#33000000', offsetX: 4, offsetY: 0 })
  }

  @Builder
  private ProfileFieldRow(label: string, value: string, showDivider: boolean): void {
    Column() {
      Row() {
        Text(label)
          .fontSize(13)
          .fontColor(this.colors().onSurfaceVariant)
          .width(68)
        Text(value.length > 0 ? value : '未填写')
          .fontSize(14)
          .fontColor(value.length > 0 ? this.colors().onSurface : this.colors().outline)
          .layoutWeight(1)
          .textAlign(TextAlign.End)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .alignItems(VerticalAlign.Center)

      if (showDivider) {
        Divider()
          .color(this.colors().outlineVariant)
          .strokeWidth(0.5)
          .margin({ left: 16, right: 16 })
      }
    }
    .width('100%')
  }

  private getProfileInfo(): UserInfo | null {
    return TokenManager.getInstance().getUserInfo();
  }

  private getFieldOrEmpty(val?: string): string {
    return val !== undefined ? val.trim() : '';
  }

  @Builder
  private MinePage(): void {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '个人中心',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          }
        })

        if (!this.isLoggedIn) {
          Column() {
            M3EmptyState({
              iconText: '○',
              title: '未登录',
              description: '登录红岩统一账号后查看与编辑个人信息。',
              actionLabel: '前往登录',
              onAction: () => {
                this.pageStack.pushPathByName(Routes.LOGIN, null);
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else {
          Scroll() {
            Column({ space: 14 }) {
              // 顶部头像与姓名卡片
              M3Card({ variant: M3CardVariant.FILLED }) {
                Row({ space: 14 }) {
                  Image(
                    this.userAvatar.length > 0
                      ? this.userAvatar
                      : $r('app.media.default_avatar')
                  )
                    .alt($r('app.media.default_avatar'))
                    .width(56)
                    .height(56)
                    .borderRadius(M3Shapes.full)
                    .objectFit(ImageFit.Cover)

                  Column({ space: 4 }) {
                    Text(this.displayUserName())
                      .fontSize(18)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.colors().onSurface)
                    Text(
                      this.getProfileInfo() !== null && this.getFieldOrEmpty(this.getProfileInfo()?.college).length > 0
                        ? this.getFieldOrEmpty(this.getProfileInfo()?.college)
                        : this.stuNum
                    )
                      .fontSize(13)
                      .fontColor(this.colors().onSurfaceVariant)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }

              // 个人信息详情卡片
              M3Card({ variant: M3CardVariant.ELEVATED, cardPadding: 4 }) {
                Column() {
                  this.ProfileFieldRow('姓名', this.getFieldOrEmpty(this.getProfileInfo()?.username), true)
                  this.ProfileFieldRow('昵称', this.getFieldOrEmpty(this.getProfileInfo()?.nickname), true)
                  this.ProfileFieldRow('学号', this.stuNum, true)
                  this.ProfileFieldRow('学院', this.getFieldOrEmpty(this.getProfileInfo()?.college), true)
                  this.ProfileFieldRow('性别', this.getFieldOrEmpty(this.getProfileInfo()?.gender), true)
                  this.ProfileFieldRow('签名', this.getFieldOrEmpty(this.getProfileInfo()?.introduction), true)
                  this.ProfileFieldRow('QQ', this.getFieldOrEmpty(this.getProfileInfo()?.qq), true)
                  this.ProfileFieldRow('手机号', this.getFieldOrEmpty(this.getProfileInfo()?.phone), false)
                }
              }

              M3TonalButton({
                label: '修改个人信息',
                buttonWidth: '100%',
                onPressed: () => {
                  this.pageStack.pushPathByName(Routes.EDIT_PROFILE, null);
                }
              })
                .margin({ top: 4 })

              M3FilledButton({
                label: '退出登录',
                onPressed: () => {
                  TokenManager.getInstance().logout();
                }
              })

              Blank().height(this.navBarHeight + 16)
            }
            .padding({ left: 16, right: 16, top: 8, bottom: 24 })
          }
          .align(Alignment.TopStart)
          .layoutWeight(1)
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
  }

  @Builder
  private PlaceholderPage(title: string, phaseHint: string): void {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: title,
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          }
        })
        Column() {
          M3EmptyState({
            iconText: '◇',
            title: `${title} 建设中`,
            description: phaseHint
          })
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Start)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
  }

  @Builder
  private RouteBuilder(name: string): void {
    if (name === Routes.LOGIN) {
      LoginPage()
    } else if (name === Routes.CLASSMATE_COURSE) {
      ClassmateCoursePage()
    } else if (name === Routes.EMPTY_ROOM) {
      EmptyRoomPage()
    } else if (name === Routes.CALENDAR) {
      CalendarPage()
    } else if (name === Routes.CAMPUS_MAP) {
      CampusMapPage()
    } else if (name === Routes.MINE) {
      this.MinePage()
    } else if (name === Routes.EDIT_PROFILE) {
      this.PlaceholderPage('编辑资料', 'Phase 4 将接入 GET/PUT /magipoke/person/info 与头像上传。')
    } else if (name === Routes.SETTINGS) {
      this.PlaceholderPage('设置', 'Phase 4 将支持接口环境切换与缓存清理。')
    } else if (name === Routes.ABOUT) {
      this.PlaceholderPage('关于掌上重邮', `开源仓库：${WebsiteUrls.GITHUB_REPO_URL}`)
    }
  }

  build() {
    Navigation(this.pageStack) {
      Stack({ alignContent: Alignment.TopStart }) {
        // 主屏：纯享个人课表
        CourseTabPage({
          onOpenDrawer: () => {
            this.openDrawer();
          }
        })

        // 左侧 Material Design 3 Modal Navigation Drawer
        if (this.isDrawerOpen) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#66000000')
            .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
            .onClick(() => {
              this.closeDrawer();
            })

          Column() {
            this.DrawerPanel()
          }
          .height('100%')
          .transition(
            TransitionEffect.translate({ x: -296 }).animation({ duration: 220, curve: Curve.EaseOut })
          )
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.RouteBuilder)
  }
}
