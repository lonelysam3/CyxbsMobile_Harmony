import { image } from '@kit.ImageKit';
import { Routes } from '../../app/Routes';
import {
  M3Card,
  M3CardVariant,
  M3EmptyState,
  M3FilterChip,
  M3LoadingView,
  M3TonalButton,
  M3TopAppBar
} from '../../core/components/M3Components';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Elevation,
  M3Shapes,
  ThemeManager
} from '../../core/theme/M3Theme';
import {
  ButtonInfo,
  ButtonInfoItem,
  MapInfo,
  PlaceDetails,
  PlaceItem
} from './MapModels';
import { MapRepository } from './MapRepository';

const CATEGORY_ALL: string = '__all__';
const CATEGORY_FAV: string = '__fav__';
const MIN_ZOOM: number = 0.7;
const MAX_ZOOM: number = 10.0;

/**
 * 红岩校园手绘地图页面
 * - 三级缓存（内存 PixelMap + 磁盘 PNG + 元数据缓存），一次加载后续秒开
 * - 最大支持 10.0x 放大，标点圆点反向缩放保持恒定尺寸
 * - 无浮空文字卡片，直接点击建筑区域或文字标签打开详情 Sheet
 */
@Component
export struct CampusMapPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;
  @StorageProp(AppStorageKeys.AUTH_LOGGED_IN) isLoggedIn: boolean = false;

  @State isLoading: boolean = true;
  @State errorText: string = '';
  @State mapInfo: MapInfo | null = null;
  @State mapPixelMap: image.PixelMap | null = null;
  @State isLoadingImage: boolean = false;
  @State imageError: string = '';
  @State buttonItems: ButtonInfoItem[] = [];
  @State favoriteIds: string[] = [];
  @State activeCategory: string = CATEGORY_ALL;
  @State searchKeyword: string = '';
  @State selectedPlaceId: string = '';

  // 地图缩放与拖拽状态
  @State mapScale: number = 1.0;
  @State baseScale: number = 1.0;
  @State offsetX: number = 0;
  @State offsetY: number = 0;
  @State startOffsetX: number = 0;
  @State startOffsetY: number = 0;
  @State viewportWidth: number = 360;
  @State viewportHeight: number = 480;

  // 详情 Sheet 状态
  @State showDetailSheet: boolean = false;
  @State isLoadingDetail: boolean = false;
  @State detailError: string = '';
  @State activePlace: PlaceItem | null = null;
  @State activeDetails: PlaceDetails | null = null;
  @State isUpdatingFav: boolean = false;

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  aboutToAppear(): void {
    const repo: MapRepository = MapRepository.getInstance();
    const cachedInfo: MapInfo | null = repo.getCachedMapBasic();
    if (cachedInfo !== null) {
      this.mapInfo = cachedInfo;
      this.buttonItems = repo.getCachedButtonInfo();
      this.isLoading = false;
      const memPm: image.PixelMap | null = repo.getCachedPixelMap(cachedInfo.picture_version);
      if (memPm !== null) {
        this.mapPixelMap = memPm;
      } else {
        this.loadMapImage(cachedInfo);
      }
      if (cachedInfo.open_site.length > 0) {
        this.selectedPlaceId = cachedInfo.open_site;
      }
      // 后台静默校验元数据与版本更新
      this.refreshMapMetadata(cachedInfo.picture_version);
    } else {
      this.loadMapData();
    }
  }

  private async loadMapImage(info: MapInfo): Promise<void> {
    if (info.map_url.length === 0) {
      this.imageError = '未获取到地图图片地址';
      return;
    }
    this.isLoadingImage = true;
    this.imageError = '';
    try {
      const pm: image.PixelMap = await MapRepository.getInstance().loadDownsampledMapPixelMap(
        info.map_url,
        info.map_width,
        info.map_height,
        info.picture_version
      );
      this.mapPixelMap = pm;
    } catch (err) {
      this.imageError = err instanceof Error ? err.message : '地图图片解码失败';
    } finally {
      this.isLoadingImage = false;
    }
  }

  private async refreshMapMetadata(oldVersion: number): Promise<void> {
    try {
      const info: MapInfo = await MapRepository.getInstance().getMapBasic();
      this.mapInfo = info;
      if (info.picture_version !== oldVersion || this.mapPixelMap === null) {
        this.loadMapImage(info);
      }
      try {
        const btns: ButtonInfo = await MapRepository.getInstance().getButtonInfo();
        if (btns !== undefined && Array.isArray(btns.button_info)) {
          this.buttonItems = btns.button_info;
        }
      } catch (_btnErr) {
        // 保留缓存按钮
      }
      if (this.isLoggedIn) {
        try {
          this.favoriteIds = await MapRepository.getInstance().getFavorites();
        } catch (_favErr) {
          // 忽略收藏拉取异常
        }
      }
    } catch (_err) {
      // 离线保留本地缓存数据
    }
  }

  private async loadMapData(): Promise<void> {
    this.isLoading = true;
    this.errorText = '';
    try {
      const info: MapInfo = await MapRepository.getInstance().getMapBasic();
      this.mapInfo = info;
      this.loadMapImage(info);
      try {
        const btns: ButtonInfo = await MapRepository.getInstance().getButtonInfo();
        if (btns !== undefined && Array.isArray(btns.button_info)) {
          this.buttonItems = btns.button_info;
        }
      } catch (_btnErr) {
        this.buttonItems = [];
      }
      if (this.isLoggedIn) {
        try {
          this.favoriteIds = await MapRepository.getInstance().getFavorites();
        } catch (_favErr) {
          this.favoriteIds = [];
        }
      }
      if (info.open_site.length > 0) {
        this.selectedPlaceId = info.open_site;
      }
    } catch (err) {
      this.errorText = err instanceof Error ? err.message : '地图加载失败';
    } finally {
      this.isLoading = false;
    }
  }

  private getMapRenderWidth(): number {
    return this.viewportWidth;
  }

  private getMapRenderHeight(): number {
    if (this.mapInfo === null || this.mapInfo.map_width <= 0 || this.mapInfo.map_height <= 0) {
      return this.viewportHeight;
    }
    return this.viewportWidth * (this.mapInfo.map_height / this.mapInfo.map_width);
  }

  private handleMapTap(event: ClickEvent): void {
    if (this.mapInfo === null) {
      return;
    }
    const renderW: number = this.getMapRenderWidth();
    const renderH: number = this.getMapRenderHeight();
    if (renderW <= 0 || renderH <= 0) {
      return;
    }
    const mapX: number = (event.x / renderW) * this.mapInfo.map_width;
    const mapY: number = (event.y / renderH) * this.mapInfo.map_height;
    const hit: PlaceItem | null = MapRepository.getInstance().hitTestPlace(this.mapInfo, mapX, mapY);
    if (hit !== null) {
      this.openPlaceDetail(hit);
    }
  }

  private getFilteredPlaces(): PlaceItem[] {
    if (this.mapInfo === null || !Array.isArray(this.mapInfo.place_list)) {
      return [];
    }
    const all: PlaceItem[] = this.mapInfo.place_list;
    if (this.activeCategory === CATEGORY_ALL) {
      return all;
    }
    if (this.activeCategory === CATEGORY_FAV) {
      const favSet: Set<string> = new Set<string>(this.favoriteIds);
      const res: PlaceItem[] = [];
      for (let i: number = 0; i < all.length; i++) {
        if (favSet.has(all[i].place_id)) {
          res.push(all[i]);
        }
      }
      return res;
    }
    for (let b: number = 0; b < this.buttonItems.length; b++) {
      if (this.buttonItems[b].title === this.activeCategory) {
        const idSet: Set<string> = new Set<string>(this.buttonItems[b].place_id);
        const res: PlaceItem[] = [];
        for (let i: number = 0; i < all.length; i++) {
          if (idSet.has(all[i].place_id)) {
            res.push(all[i]);
          }
        }
        return res;
      }
    }
    return all;
  }

  /**
   * 地图覆盖圆点：全部模式下仅标记当前选中建筑；分类/收藏模式下标记该类建筑
   */
  private getVisibleMapPins(): PlaceItem[] {
    const filtered: PlaceItem[] = this.getFilteredPlaces();
    if (this.activeCategory !== CATEGORY_ALL) {
      return filtered;
    }
    const pins: PlaceItem[] = [];
    for (let i: number = 0; i < filtered.length; i++) {
      if (filtered[i].place_id === this.selectedPlaceId) {
        pins.push(filtered[i]);
        break;
      }
    }
    return pins;
  }

  private resetView(): void {
    animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.mapScale = 1.0;
      this.baseScale = 1.0;
      this.offsetX = 0;
      this.offsetY = 0;
      this.startOffsetX = 0;
      this.startOffsetY = 0;
    });
  }

  private applyZoomScale(target: number): void {
    const clamped: number = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, Math.round(target * 10) / 10));
    this.mapScale = clamped;
    this.baseScale = clamped;
    if (clamped < 0.85) {
      this.offsetX = 0;
      this.offsetY = 0;
      this.startOffsetX = 0;
      this.startOffsetY = 0;
    }
  }

  private async handleSearch(): Promise<void> {
    const keyword: string = this.searchKeyword.trim();
    if (keyword.length === 0 || this.mapInfo === null) {
      return;
    }
    const places: PlaceItem[] = this.mapInfo.place_list;
    for (let i: number = 0; i < places.length; i++) {
      if (places[i].place_name.indexOf(keyword) >= 0) {
        this.openPlaceDetail(places[i]);
        return;
      }
    }
    try {
      const placeId: string = await MapRepository.getInstance().searchPlace(keyword);
      if (placeId.length > 0) {
        for (let i: number = 0; i < places.length; i++) {
          if (places[i].place_id === placeId) {
            this.openPlaceDetail(places[i]);
            return;
          }
        }
      }
      this.getUIContext().showAlertDialog({
        title: '未找到地点',
        message: `没有找到与“${keyword}”相关的校园地点。`,
        confirm: {
          value: '知道了',
          action: () => {
          }
        }
      });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '搜索失败';
      this.getUIContext().showAlertDialog({
        title: '搜索失败',
        message: msg,
        confirm: {
          value: '知道了',
          action: () => {
          }
        }
      });
    }
  }

  private async openPlaceDetail(place: PlaceItem): Promise<void> {
    this.selectedPlaceId = place.place_id;
    this.activePlace = place;
    this.activeDetails = null;
    this.detailError = '';
    this.isLoadingDetail = true;
    this.showDetailSheet = true;
    try {
      this.activeDetails = await MapRepository.getInstance().getPlaceDetails(place.place_id);
    } catch (err) {
      this.detailError = err instanceof Error ? err.message : '获取地点详情失败';
    } finally {
      this.isLoadingDetail = false;
    }
  }

  private isPlaceFavorite(placeId: string): boolean {
    return this.favoriteIds.indexOf(placeId) >= 0;
  }

  private async toggleFavorite(placeId: string): Promise<void> {
    if (!this.isLoggedIn) {
      this.showDetailSheet = false;
      this.pageStack.pushPathByName(Routes.LOGIN, null);
      return;
    }
    if (this.isUpdatingFav) {
      return;
    }
    this.isUpdatingFav = true;
    try {
      if (this.isPlaceFavorite(placeId)) {
        await MapRepository.getInstance().removeFavorite(placeId);
        const next: string[] = [];
        for (let i: number = 0; i < this.favoriteIds.length; i++) {
          if (this.favoriteIds[i] !== placeId) {
            next.push(this.favoriteIds[i]);
          }
        }
        this.favoriteIds = next;
      } else {
        await MapRepository.getInstance().addFavorite(placeId);
        const next: string[] = this.favoriteIds.slice();
        next.push(placeId);
        this.favoriteIds = next;
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '操作失败';
      this.getUIContext().showAlertDialog({
        title: '收藏操作失败',
        message: msg,
        confirm: {
          value: '知道了',
          action: () => {
          }
        }
      });
    } finally {
      this.isUpdatingFav = false;
    }
  }

  @Builder
  private TopActions(): void {
    if (Math.abs(this.mapScale - 1.0) > 0.02 || Math.abs(this.offsetX) > 2 || Math.abs(this.offsetY) > 2) {
      M3TonalButton({
        label: '重置视角',
        onPressed: () => {
          this.resetView();
        }
      })
    }
  }

  @Builder
  private PlaceDetailSheet(): void {
    Column({ space: 10 }) {
      Row() {
        Text(this.activePlace !== null ? this.activePlace.place_name : '地点详情')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.colors().onSurface)
          .layoutWeight(1)

        if (this.activePlace !== null) {
          M3TonalButton({
            label: this.isPlaceFavorite(this.activePlace.place_id) ? '已收藏' : '收藏',
            onPressed: () => {
              if (this.activePlace !== null) {
                this.toggleFavorite(this.activePlace.place_id);
              }
            }
          })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 16, top: 18 })
      .alignItems(VerticalAlign.Center)

      if (this.isLoadingDetail) {
        M3LoadingView()
      } else if (this.detailError.length > 0) {
        M3EmptyState({
          iconText: '!',
          title: '详情加载失败',
          description: this.detailError
        })
      } else if (this.activeDetails !== null) {
        Scroll() {
          Column({ space: 14 }) {
            // 安全判断数组（后端可选字段可能返回 JSON null）
            if (Array.isArray(this.activeDetails.place_attribute) && this.activeDetails.place_attribute.length > 0) {
              M3Card({ variant: M3CardVariant.FILLED, cardPadding: 14 }) {
                Column({ space: 6 }) {
                  Text('建筑信息')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.colors().onSurfaceVariant)
                  ForEach(this.activeDetails.place_attribute, (attr: string, idx: number) => {
                    Text(attr)
                      .fontSize(13)
                      .fontColor(this.colors().onSurface)
                  }, (attr: string, idx: number) => `attr_${idx}`)
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }

            if (Array.isArray(this.activeDetails.tags) && this.activeDetails.tags.length > 0) {
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.activeDetails.tags, (tag: string, idx: number) => {
                    Text(tag)
                      .fontSize(12)
                      .fontColor(this.colors().onPrimaryContainer)
                      .backgroundColor(this.colors().primaryContainer)
                      .borderRadius(M3Shapes.full)
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  }, (tag: string, idx: number) => `tg_${idx}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
            }

            if (Array.isArray(this.activeDetails.images) && this.activeDetails.images.length > 0) {
              Column({ space: 8 }) {
                Text('实景照片')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onSurfaceVariant)
                Scroll() {
                  Row({ space: 10 }) {
                    ForEach(this.activeDetails.images, (imgUrl: string, idx: number) => {
                      Image(imgUrl)
                        .width(220)
                        .height(146)
                        .borderRadius(M3Shapes.medium)
                        .objectFit(ImageFit.Cover)
                        .backgroundColor(this.colors().surfaceContainerHigh)
                    }, (imgUrl: string, idx: number) => `img_${idx}`)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            Blank().height(24)
          }
          .padding({ left: 16, right: 16, top: 4 })
        }
        .align(Alignment.TopStart)
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().surface)
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '校园地图',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          },
          trailing: () => {
            this.TopActions();
          }
        })

        if (this.isLoading) {
          Column() {
            M3LoadingView()
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else if (this.errorText.length > 0 || this.mapInfo === null) {
          Column() {
            M3EmptyState({
              iconText: '◈',
              title: '地图加载失败',
              description: this.errorText.length > 0 ? this.errorText : '未获取到地图数据',
              actionLabel: '重新加载',
              onAction: () => {
                this.loadMapData();
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else {
          // 统一单胶囊 M3 搜索栏（与同学课表风格一致）
          Column() {
            Row() {
              Text('⌕')
                .fontSize(17)
                .fontColor(this.colors().onSurfaceVariant)

              TextInput({
                placeholder: this.mapInfo.hot_word.length > 0 ? `搜索地点（如 ${this.mapInfo.hot_word}）` : '搜索校园地点',
                text: this.searchKeyword
              })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(Color.Transparent)
                .fontColor(this.colors().onSurface)
                .placeholderColor(this.colors().outline)
                .padding({ left: 8, right: 6 })
                .onChange((val: string) => {
                  this.searchKeyword = val;
                })
                .onSubmit(() => {
                  this.handleSearch();
                })

              if (this.searchKeyword.length > 0) {
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  Text('×')
                    .fontSize(18)
                    .fontColor(this.colors().onSurfaceVariant)
                }
                .width(30)
                .height(30)
                .backgroundColor(Color.Transparent)
                .margin({ right: 4 })
                .onClick(() => {
                  this.searchKeyword = '';
                })
              }

              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                Text('搜索')
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onPrimary)
              }
              .height(36)
              .padding({ left: 16, right: 16 })
              .borderRadius(M3Shapes.full)
              .backgroundColor(this.colors().primary)
              .onClick(() => {
                this.handleSearch();
              })
            }
            .width('100%')
            .height(48)
            .padding({ left: 14, right: 6 })
            .borderRadius(M3Shapes.full)
            .backgroundColor(this.colors().surfaceContainerHigh)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 4, bottom: 8 })
          .backgroundColor(this.colors().surface)

          // 分类按钮栏
          Scroll() {
            Row({ space: 8 }) {
              M3FilterChip({
                label: '全部',
                selected: this.activeCategory === CATEGORY_ALL,
                onToggle: () => {
                  this.activeCategory = CATEGORY_ALL;
                }
              })
              M3FilterChip({
                label: `收藏(${this.favoriteIds.length})`,
                selected: this.activeCategory === CATEGORY_FAV,
                onToggle: () => {
                  this.activeCategory = CATEGORY_FAV;
                }
              })
              ForEach(this.buttonItems, (item: ButtonInfoItem) => {
                M3FilterChip({
                  label: item.title,
                  selected: this.activeCategory === item.title,
                  onToggle: () => {
                    this.activeCategory = item.title;
                  }
                })
              }, (item: ButtonInfoItem) => `mb_${item.title}`)
            }
            .padding({ left: 12, right: 12, bottom: 8 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.Start)
          .scrollBar(BarState.Off)
          .width('100%')
          .backgroundColor(this.colors().surface)

          // 交互式手绘地图视口 + 悬浮缩放条（移除底部快捷地点条，空间全部留给地图）
          Stack({ alignContent: Alignment.Bottom }) {
            Stack({ alignContent: Alignment.Center }) {
              if (this.mapPixelMap !== null) {
                Stack({ alignContent: Alignment.TopStart }) {
                  Image(this.mapPixelMap)
                    .width(this.getMapRenderWidth())
                    .height(this.getMapRenderHeight())
                    .objectFit(ImageFit.Contain)
                    .onClick((event: ClickEvent) => {
                      this.handleMapTap(event);
                    })

                  // 极简标点圆点（反向缩放保持视觉大小恒定）
                  ForEach(this.getVisibleMapPins(), (place: PlaceItem) => {
                    if (this.mapInfo !== null && this.mapInfo.map_width > 0 && this.mapInfo.map_height > 0) {
                      Column()
                        .width(this.selectedPlaceId === place.place_id ? 12 : 9)
                        .height(this.selectedPlaceId === place.place_id ? 12 : 9)
                        .borderRadius(M3Shapes.full)
                        .backgroundColor(
                          this.selectedPlaceId === place.place_id
                            ? this.colors().primary
                            : (this.isPlaceFavorite(place.place_id)
                              ? this.colors().tertiary
                              : this.colors().primary)
                        )
                        .border({
                          width: this.selectedPlaceId === place.place_id ? 2 : 1.5,
                          color: '#FFFFFF'
                        })
                        .shadow({ radius: 4, color: '#44000000', offsetX: 0, offsetY: 1 })
                        .scale({
                          x: 1 / Math.max(0.5, this.mapScale),
                          y: 1 / Math.max(0.5, this.mapScale)
                        })
                        .position({
                          x: (place.place_center_x / this.mapInfo.map_width) * this.getMapRenderWidth() -
                            (this.selectedPlaceId === place.place_id ? 6 : 4.5),
                          y: (place.place_center_y / this.mapInfo.map_height) * this.getMapRenderHeight() -
                            (this.selectedPlaceId === place.place_id ? 6 : 4.5)
                        })
                        .onClick(() => {
                          this.openPlaceDetail(place);
                        })
                    }
                  }, (place: PlaceItem) => `dot_${place.place_id}_${this.selectedPlaceId === place.place_id ? 1 : 0}`)
                }
                .width(this.getMapRenderWidth())
                .height(this.getMapRenderHeight())
                .scale({ x: this.mapScale, y: this.mapScale })
                .translate({ x: this.offsetX, y: this.offsetY })
              } else if (this.isLoadingImage) {
                M3LoadingView()
              } else {
                M3EmptyState({
                  iconText: '◈',
                  title: '地图图片加载失败',
                  description: this.imageError.length > 0 ? this.imageError : '请检查网络后重试',
                  actionLabel: '重试下载',
                  onAction: () => {
                    if (this.mapInfo !== null) {
                      this.loadMapImage(this.mapInfo);
                    }
                  }
                })
              }
            }
            .width('100%')
            .height('100%')
            .clip(true)
            .backgroundColor('#B3C2F9')
            .onAreaChange((_oldVal: Area, newVal: Area) => {
              const w: number = Number(newVal.width);
              const h: number = Number(newVal.height);
              if (!isNaN(w) && w > 100 && Math.abs(w - this.viewportWidth) >= 2) {
                this.viewportWidth = w;
              }
              if (!isNaN(h) && h > 100 && Math.abs(h - this.viewportHeight) >= 2) {
                this.viewportHeight = h;
              }
            })
            .gesture(
              GestureGroup(
                GestureMode.Parallel,
                PinchGesture({ fingers: 2 })
                  .onActionStart(() => {
                    this.baseScale = this.mapScale;
                  })
                  .onActionUpdate((event: GestureEvent) => {
                    const nextScale: number = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, this.baseScale * event.scale));
                    this.mapScale = nextScale;
                  }),
                PanGesture()
                  .onActionStart(() => {
                    this.startOffsetX = this.offsetX;
                    this.startOffsetY = this.offsetY;
                  })
                  .onActionUpdate((event: GestureEvent) => {
                    this.offsetX = this.startOffsetX + event.offsetX;
                    this.offsetY = this.startOffsetY + event.offsetY;
                  })
              )
            )

            // 悬浮 M3 缩放控制条（0.7x - 10.0x）
            Row({ space: 6 }) {
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('−')
                  .fontSize(18)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onSurface)
              }
              .width(32)
              .height(32)
              .backgroundColor(this.colors().surfaceContainerHigh)
              .onClick(() => {
                animateTo({ duration: 150, curve: Curve.EaseOut }, () => {
                  this.applyZoomScale(this.mapScale - 0.8);
                });
              })

              Slider({
                value: this.mapScale,
                min: MIN_ZOOM,
                max: MAX_ZOOM,
                step: 0.1,
                style: SliderStyle.OutSet
              })
                .layoutWeight(1)
                .selectedColor(this.colors().primary)
                .blockColor(this.colors().primary)
                .trackColor(this.colors().outlineVariant)
                .onChange((val: number) => {
                  this.applyZoomScale(val);
                })

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('+')
                  .fontSize(18)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onSurface)
              }
              .width(32)
              .height(32)
              .backgroundColor(this.colors().surfaceContainerHigh)
              .onClick(() => {
                animateTo({ duration: 150, curve: Curve.EaseOut }, () => {
                  this.applyZoomScale(this.mapScale + 0.8);
                });
              })

              Text(`${this.mapScale.toFixed(1)}x`)
                .fontSize(11.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.colors().onSurfaceVariant)
                .width(38)
                .textAlign(TextAlign.End)
            }
            .width('92%')
            .height(44)
            .padding({ left: 8, right: 12 })
            .margin({ bottom: 14 + this.navBarHeight })
            .borderRadius(M3Shapes.full)
            .backgroundColor(
              this.isDark
                ? this.colors().surfaceContainerLow
                : this.colors().surfaceContainerLowest
            )
            .border({ width: 0.5, color: this.isDark ? '#22FFFFFF' : '#141B2E4B' })
            .shadow(M3Elevation.level2(this.isDark))
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .layoutWeight(1)
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
      .bindSheet($$this.showDetailSheet, this.PlaceDetailSheet(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        backgroundColor: this.colors().surface,
        dragBar: true
      })
    }
    .hideTitleBar(true)
  }
}
