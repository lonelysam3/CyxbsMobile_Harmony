import {
  M3EmptyState,
  M3LoadingView,
  M3TonalButton,
  M3TopAppBar
} from '../../core/components/M3Components';
import {
  AppStorageKeys,
  M3ColorScheme,
  ThemeManager
} from '../../core/theme/M3Theme';
import { CalendarRepository, SchoolCalendarCdnBean } from './CalendarRepository';

/**
 * 官方校历图片页面（对齐上游 GET /magipoke-jwzx/schoolCalendarCDN）
 * - 优先展示缓存元数据对应的校历图片，同时后台刷新最新版本
 * - 支持双指缩放与拖动查看细节
 */
@Component
export struct CalendarPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  @State imageUrl: string = '';
  @State picVersion: number = 0;
  @State isLoading: boolean = false;
  @State isRefreshing: boolean = false;
  @State errorText: string = '';
  @State imgLoadError: boolean = false;

  // 缩放与拖动状态
  @State imgScale: number = 1.0;
  @State baseScale: number = 1.0;
  @State offsetX: number = 0;
  @State offsetY: number = 0;
  @State startOffsetX: number = 0;
  @State startOffsetY: number = 0;

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  aboutToAppear(): void {
    const cached: SchoolCalendarCdnBean | null = CalendarRepository.getInstance().getCachedCalendar();
    if (cached !== null) {
      this.imageUrl = CalendarRepository.buildVersionedImageUrl(cached);
      this.picVersion = cached.pic_version;
      this.loadCalendar(true);
    } else {
      this.loadCalendar(false);
    }
  }

  private async loadCalendar(background: boolean): Promise<void> {
    if (background) {
      this.isRefreshing = true;
    } else {
      this.isLoading = true;
    }
    this.errorText = '';
    try {
      const latest: SchoolCalendarCdnBean = await CalendarRepository.getInstance().fetchCalendarCdn();
      this.imageUrl = CalendarRepository.buildVersionedImageUrl(latest);
      this.picVersion = latest.pic_version;
      this.imgLoadError = false;
    } catch (err) {
      if (this.imageUrl.length === 0) {
        this.errorText = err instanceof Error ? err.message : '校历加载失败';
      }
    } finally {
      this.isLoading = false;
      this.isRefreshing = false;
    }
  }

  private resetView(): void {
    animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.imgScale = 1.0;
      this.baseScale = 1.0;
      this.offsetX = 0;
      this.offsetY = 0;
      this.startOffsetX = 0;
      this.startOffsetY = 0;
    });
  }

  private isTransformed(): boolean {
    return this.imgScale > 1.01 || Math.abs(this.offsetX) > 2 || Math.abs(this.offsetY) > 2;
  }

  @Builder
  private TopActions(): void {
    if (this.isTransformed()) {
      M3TonalButton({
        label: '重置',
        onPressed: () => {
          this.resetView();
        }
      })
    } else {
      M3TonalButton({
        label: this.isRefreshing ? '刷新中' : '刷新',
        isEnabled: !this.isRefreshing && !this.isLoading,
        onPressed: () => {
          this.loadCalendar(this.imageUrl.length > 0);
        }
      })
    }
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '校历',
          subtitle: this.picVersion > 0 ? `v${this.picVersion} · 双指缩放查看` : '双指缩放查看',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          },
          trailing: () => {
            this.TopActions();
          }
        })

        if (this.isLoading && this.imageUrl.length === 0) {
          Column() {
            M3LoadingView({ message: '正在获取校历图片...' })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else if ((this.errorText.length > 0 && this.imageUrl.length === 0) || this.imgLoadError) {
          Column() {
            M3EmptyState({
              iconText: '▤',
              title: '校历图片加载失败',
              description: this.errorText.length > 0 ? this.errorText : '请检查网络连接后重试',
              actionLabel: '重新加载',
              onAction: () => {
                this.imgLoadError = false;
                this.loadCalendar(false);
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else if (this.imageUrl.length > 0) {
          Stack({ alignContent: Alignment.Top }) {
            Scroll() {
              Column() {
                Image(this.imageUrl)
                  .width('100%')
                  .objectFit(ImageFit.Contain)
                  .scale({ x: this.imgScale, y: this.imgScale })
                  .translate({ x: this.offsetX, y: this.offsetY })
                  .onError(() => {
                    this.imgLoadError = true;
                  })

                Blank().height(this.navBarHeight + 16)
              }
              .width('100%')
              .padding({ left: 8, right: 8, top: 8 })
            }
            .align(Alignment.TopStart)
            .width('100%')
            .height('100%')
            .scrollBar(BarState.Off)
          }
          .width('100%')
          .layoutWeight(1)
          .clip(true)
          .backgroundColor(this.colors().background)
          .gesture(
            GestureGroup(
              GestureMode.Parallel,
              PinchGesture({ fingers: 2 })
                .onActionStart(() => {
                  this.baseScale = this.imgScale;
                })
                .onActionUpdate((event: GestureEvent) => {
                  this.imgScale = Math.max(1.0, Math.min(3.5, this.baseScale * event.scale));
                }),
              PanGesture()
                .onActionStart(() => {
                  this.startOffsetX = this.offsetX;
                  this.startOffsetY = this.offsetY;
                })
                .onActionUpdate((event: GestureEvent) => {
                  if (this.imgScale > 1.01) {
                    this.offsetX = this.startOffsetX + event.offsetX;
                    this.offsetY = this.startOffsetY + event.offsetY;
                  }
                })
            )
          )
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
  }
}
