import {
  AppStorageKeys,
  M3ColorScheme,
  M3Elevation,
  M3Shapes,
  M3Typography,
  ThemeManager
} from '../theme/M3Theme';

/**
 * Material Design 3 卡片变体
 */
export enum M3CardVariant {
  ELEVATED = 'elevated',
  FILLED = 'filled',
  OUTLINED = 'outlined'
}

/**
 * Material Design 3 顶部应用栏（自动适配沉浸式状态栏高度）
 */
@Component
export struct M3TopAppBar {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop showBack: boolean = false;
  @Prop showMenu: boolean = false;
  @Prop barBackground: string = '';
  @Prop barHeight: number = 56;
  onBack?: () => void;
  onMenuClick?: () => void;
  onTitleClick?: () => void;

  @BuilderParam trailing: () => void = this.emptyTrailing;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.STATUS_BAR_HEIGHT) statusBarHeight: number = 0;

  @Builder
  private emptyTrailing(): void {
  }

  build() {
    Column() {
      // 状态栏安全区
      Blank().height(this.statusBarHeight)

      Row() {
        if (this.showBack) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Text('←')
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor(ThemeManager.getColors(this.isDark).onSurface)
          }
          .width(44)
          .height(44)
          .backgroundColor(Color.Transparent)
          .margin({ right: 2 })
          .onClick(() => {
            if (this.onBack !== undefined) {
              this.onBack();
            }
          })
        } else if (this.showMenu) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Text('☰')
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor(ThemeManager.getColors(this.isDark).onSurface)
          }
          .width(44)
          .height(44)
          .backgroundColor(Color.Transparent)
          .margin({ right: 2 })
          .onClick(() => {
            if (this.onMenuClick !== undefined) {
              this.onMenuClick();
            }
          })
        }

        Column({ space: 2 }) {
          Text(this.title)
            .fontSize(M3Typography.titleLarge)
            .fontWeight(FontWeight.Medium)
            .letterSpacing(0.2)
            .fontColor(ThemeManager.getColors(this.isDark).onSurface)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.subtitle.length > 0) {
            Text(this.subtitle)
              .fontSize(M3Typography.bodySmall)
              .fontColor(ThemeManager.getColors(this.isDark).onSurfaceVariant)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .onClick(() => {
          if (this.onTitleClick !== undefined) {
            this.onTitleClick();
          }
        })

        this.trailing()
      }
      .width('100%')
      .height(this.barHeight)
      .padding({ left: (this.showBack || this.showMenu) ? 8 : 16, right: 12 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .backgroundColor(
      this.barBackground.length > 0
        ? this.barBackground
        : ThemeManager.getColors(this.isDark).surface
    )
  }
}

/**
 * Material Design 3 卡片容器
 * - ELEVATED: 亮色白底 + 冷调 Level 1 海拔阴影；暗色 tonal surface + 微弱高光描边
 * - FILLED: 鲜明 Material You 色调容器（surfaceContainerHigh），无边框
 * - OUTLINED: 清晰轮廓线卡片（1vp outlineVariant）
 * - 支持按压态缩微与反馈层
 */
@Component
export struct M3Card {
  @Prop variant: M3CardVariant = M3CardVariant.ELEVATED;
  @Prop cardPadding: number = 16;
  @Prop cornerRadius: number = M3Shapes.large;
  @BuilderParam content: () => void = this.emptyContent;
  onCardClick?: () => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @State isPressed: boolean = false;

  @Builder
  private emptyContent(): void {
  }

  private getBgColor(): string {
    const colors: M3ColorScheme = ThemeManager.getColors(this.isDark);
    if (this.variant === M3CardVariant.FILLED) {
      return this.isPressed ? colors.surfaceContainerHighest : colors.surfaceContainerHigh;
    }
    if (this.variant === M3CardVariant.OUTLINED) {
      return this.isPressed ? colors.surfaceContainerLow : colors.surfaceContainerLowest;
    }
    if (this.isDark) {
      return this.isPressed ? colors.surfaceContainer : colors.surfaceContainerLow;
    }
    return this.isPressed ? colors.surfaceContainerLow : colors.surfaceContainerLowest;
  }

  private getBorder(): BorderOptions {
    const colors: M3ColorScheme = ThemeManager.getColors(this.isDark);
    if (this.variant === M3CardVariant.OUTLINED) {
      return { width: 1, color: colors.outlineVariant };
    }
    if (this.variant === M3CardVariant.ELEVATED) {
      return { width: 0.5, color: this.isDark ? '#1AFFFFFF' : '#101B2E4B' };
    }
    return { width: 0, color: Color.Transparent };
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .padding(this.cardPadding)
    .backgroundColor(this.getBgColor())
    .borderRadius(this.cornerRadius)
    .border(this.getBorder())
    .shadow(
      this.variant === M3CardVariant.ELEVATED
        ? M3Elevation.level1(this.isDark)
        : { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
    )
    .scale({
      x: this.onCardClick !== undefined && this.isPressed ? 0.985 : 1.0,
      y: this.onCardClick !== undefined && this.isPressed ? 0.985 : 1.0
    })
    .animation({ duration: 120, curve: Curve.EaseOut })
    .onTouch((event: TouchEvent) => {
      if (this.onCardClick === undefined) {
        return;
      }
      if (event.type === TouchType.Down) {
        this.isPressed = true;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.isPressed = false;
      }
    })
    .onClick(() => {
      if (this.onCardClick !== undefined) {
        this.onCardClick();
      }
    })
  }
}

/**
 * Material Design 3 实心胶囊按钮（Filled Button）
 */
@Component
export struct M3FilledButton {
  @Prop label: string = '';
  @Prop isLoading: boolean = false;
  @Prop isEnabled: boolean = true;
  @Prop buttonWidth: string = '100%';
  onPressed?: () => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      Row({ space: 8 }) {
        if (this.isLoading) {
          LoadingProgress()
            .width(18)
            .height(18)
            .color(ThemeManager.getColors(this.isDark).onPrimary)
        }
        Text(this.label)
          .fontSize(M3Typography.labelLarge)
          .fontWeight(FontWeight.Medium)
          .letterSpacing(0.4)
          .fontColor(ThemeManager.getColors(this.isDark).onPrimary)
      }
      .justifyContent(FlexAlign.Center)
    }
    .width(this.buttonWidth)
    .height(46)
    .enabled(this.isEnabled && !this.isLoading)
    .backgroundColor(ThemeManager.getColors(this.isDark).primary)
    .shadow(this.isEnabled && !this.isDark ? M3Elevation.level1(false) : { radius: 0, color: Color.Transparent })
    .opacity(this.isEnabled ? 1.0 : 0.45)
    .onClick(() => {
      if (this.onPressed !== undefined) {
        this.onPressed();
      }
    })
  }
}

/**
 * Material Design 3 色调胶囊按钮（Tonal Button）
 */
@Component
export struct M3TonalButton {
  @Prop label: string = '';
  @Prop isEnabled: boolean = true;
  @Prop buttonWidth: string = 'auto';
  onPressed?: () => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: true }) {
      Text(this.label)
        .fontSize(M3Typography.labelLarge)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(0.3)
        .fontColor(ThemeManager.getColors(this.isDark).onSecondaryContainer)
        .padding({ left: 16, right: 16 })
    }
    .width(this.buttonWidth)
    .height(40)
    .enabled(this.isEnabled)
    .backgroundColor(ThemeManager.getColors(this.isDark).secondaryContainer)
    .opacity(this.isEnabled ? 1.0 : 0.45)
    .onClick(() => {
      if (this.onPressed !== undefined) {
        this.onPressed();
      }
    })
  }
}

/**
 * Material Design 3 筛选标签（Filter Chip）
 */
@Component
export struct M3FilterChip {
  @Prop label: string = '';
  @Prop selected: boolean = false;
  onToggle?: () => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @State isPressed: boolean = false;

  build() {
    Row({ space: 6 }) {
      if (this.selected) {
        Text('✓')
          .fontSize(12.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(ThemeManager.getColors(this.isDark).onSecondaryContainer)
      }
      Text(this.label)
        .fontSize(M3Typography.labelMedium)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(0.2)
        .fontColor(
          this.selected
            ? ThemeManager.getColors(this.isDark).onSecondaryContainer
            : ThemeManager.getColors(this.isDark).onSurfaceVariant
        )
    }
    .height(32)
    .padding({ left: this.selected ? 10 : 14, right: 14 })
    .borderRadius(M3Shapes.small)
    .backgroundColor(
      this.selected
        ? ThemeManager.getColors(this.isDark).secondaryContainer
        : (this.isPressed ? ThemeManager.getColors(this.isDark).surfaceContainerHigh : Color.Transparent)
    )
    .border({
      width: 1,
      color: this.selected
        ? Color.Transparent
        : ThemeManager.getColors(this.isDark).outline
    })
    .scale({ x: this.isPressed ? 0.96 : 1.0, y: this.isPressed ? 0.96 : 1.0 })
    .animation({ duration: 150, curve: Curve.EaseOut })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.isPressed = true;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.isPressed = false;
      }
    })
    .onClick(() => {
      if (this.onToggle !== undefined) {
        this.onToggle();
      }
    })
  }
}

/**
 * 通用空状态视图
 */
@Component
export struct M3EmptyState {
  @Prop iconText: string = '○';
  @Prop title: string = '暂无内容';
  @Prop description: string = '';
  @Prop actionLabel: string = '';
  onAction?: () => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;

  build() {
    Column({ space: 10 }) {
      Text(this.iconText)
        .fontSize(36)
        .fontColor(ThemeManager.getColors(this.isDark).primary)
      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(ThemeManager.getColors(this.isDark).onSurface)
      if (this.description.length > 0) {
        Text(this.description)
          .fontSize(13)
          .fontColor(ThemeManager.getColors(this.isDark).onSurfaceVariant)
          .textAlign(TextAlign.Center)
          .padding({ left: 24, right: 24 })
      }
      if (this.actionLabel.length > 0) {
        M3TonalButton({
          label: this.actionLabel,
          onPressed: () => {
            if (this.onAction !== undefined) {
              this.onAction();
            }
          }
        })
          .margin({ top: 6 })
      }
    }
    .width('100%')
    .padding({ top: 48, bottom: 48 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}

/**
 * 通用加载指示视图
 */
@Component
export struct M3LoadingView {
  @Prop message: string = '加载中...';
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;

  build() {
    Column({ space: 12 }) {
      LoadingProgress()
        .width(36)
        .height(36)
        .color(ThemeManager.getColors(this.isDark).primary)
      Text(this.message)
        .fontSize(13)
        .fontColor(ThemeManager.getColors(this.isDark).onSurfaceVariant)
    }
    .width('100%')
    .padding({ top: 48, bottom: 48 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
