import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { http } from '@kit.NetworkKit';
import { ApiPaths } from '../../core/config/ApiConfig';
import { ApiStatus } from '../../core/network/ApiModels';
import { HttpClient } from '../../core/network/HttpClient';
import { PreferencesStore } from '../../core/storage/PreferencesStore';
import { AppStorageKeys } from '../../core/theme/M3Theme';
import { Logger } from '../../core/utils/Logger';
import {
  ButtonInfo,
  ButtonInfoItem,
  MapInfo,
  PlaceBuildingItem,
  PlaceDetails,
  PlaceItem,
  RawButtonInfo,
  RawButtonInfoItem,
  RawFavoritePlaceSimple,
  RawMapInfo,
  RawPlaceItem,
  RawPlaceSearch
} from './MapModels';

const TAG: string = 'MapRepository';
const MAP_MAX_EDGE_CANDIDATES: number[] = [6144, 4096, 2048];
const KEY_MAP_BASIC_CACHE: string = 'campus_map_basic_cache';
const KEY_MAP_BUTTON_CACHE: string = 'campus_map_button_cache';

/**
 * 校园手绘地图数据仓库（对接 /magipoke-stumap/*）
 * - 三级缓存：内存 PixelMap + 本地磁盘 PNG + Preferences 元数据（一次加载，后续秒开）
 * - 统一将后端数字型 place_id / open_site 归一化为 string
 * - 下载超大图（如 8022x14267 PNG）后自动按 6144 -> 4096 -> 2048 降采样解码
 */
export class MapRepository {
  private static instance: MapRepository | null = null;
  private cachedPixelMap: image.PixelMap | null = null;
  private cachedVersion: number = -1;

  static getInstance(): MapRepository {
    if (MapRepository.instance === null) {
      MapRepository.instance = new MapRepository();
    }
    return MapRepository.instance;
  }

  private toStrId(val: string | number | undefined): string {
    if (val === undefined) {
      return '';
    }
    return String(val);
  }

  private getMapCacheFilePath(pictureVersion: number): string {
    const dir: string = AppStorage.get<string>(AppStorageKeys.FILES_DIR) ?? '';
    if (dir.length === 0) {
      return '';
    }
    return `${dir}/campus_map_v${pictureVersion}.png`;
  }

  getCachedMapBasic(): MapInfo | null {
    const raw: string = PreferencesStore.getInstance().getString(KEY_MAP_BASIC_CACHE, '');
    if (raw.length === 0) {
      return null;
    }
    try {
      const parsed: MapInfo = JSON.parse(raw) as MapInfo;
      if (parsed.map_url !== undefined && Array.isArray(parsed.place_list)) {
        return parsed;
      }
      return null;
    } catch (_err) {
      return null;
    }
  }

  getCachedButtonInfo(): ButtonInfoItem[] {
    const raw: string = PreferencesStore.getInstance().getString(KEY_MAP_BUTTON_CACHE, '');
    if (raw.length === 0) {
      return [];
    }
    try {
      const parsed: ButtonInfo = JSON.parse(raw) as ButtonInfo;
      return Array.isArray(parsed.button_info) ? parsed.button_info : [];
    } catch (_err) {
      return [];
    }
  }

  getCachedPixelMap(pictureVersion: number): image.PixelMap | null {
    if (this.cachedPixelMap !== null && this.cachedVersion === pictureVersion) {
      return this.cachedPixelMap;
    }
    return null;
  }

  async getMapBasic(): Promise<MapInfo> {
    const raw: RawMapInfo = await HttpClient.getInstance().get<RawMapInfo>(
      ApiPaths.MAP_BASIC,
      undefined,
      false
    );
    const places: PlaceItem[] = [];
    if (raw.place_list !== undefined && Array.isArray(raw.place_list)) {
      for (let i: number = 0; i < raw.place_list.length; i++) {
        const p: RawPlaceItem = raw.place_list[i];
        const bList: PlaceBuildingItem[] = Array.isArray(p.building_list) ? p.building_list : [];
        places.push({
          place_name: p.place_name !== undefined ? p.place_name : '',
          place_id: this.toStrId(p.place_id),
          place_center_x: p.place_center_x,
          place_center_y: p.place_center_y,
          building_list: bList,
          tag_left: p.tag_left,
          tag_right: p.tag_right,
          tag_top: p.tag_top,
          tag_bottom: p.tag_bottom
        });
      }
    }
    const info: MapInfo = {
      hot_word: raw.hot_word !== undefined ? raw.hot_word : '',
      place_list: places,
      map_url: raw.map_url !== undefined ? raw.map_url : '',
      map_width: raw.map_width,
      map_height: raw.map_height,
      map_background_color: raw.map_background_color !== undefined ? raw.map_background_color : '',
      picture_version: raw.picture_version,
      open_site: this.toStrId(raw.open_site)
    };
    PreferencesStore.getInstance().putString(KEY_MAP_BASIC_CACHE, JSON.stringify(info));
    return info;
  }

  async getButtonInfo(): Promise<ButtonInfo> {
    const raw: RawButtonInfo = await HttpClient.getInstance().get<RawButtonInfo>(
      ApiPaths.MAP_BUTTON,
      undefined,
      false
    );
    const items: ButtonInfoItem[] = [];
    if (raw !== undefined && Array.isArray(raw.button_info)) {
      for (let i: number = 0; i < raw.button_info.length; i++) {
        const b: RawButtonInfoItem = raw.button_info[i];
        const ids: string[] = [];
        if (Array.isArray(b.place_id)) {
          for (let j: number = 0; j < b.place_id.length; j++) {
            ids.push(this.toStrId(b.place_id[j]));
          }
        }
        items.push({
          title: b.title,
          place_id: ids,
          is_hot: b.is_hot
        });
      }
    }
    const info: ButtonInfo = { button_info: items };
    PreferencesStore.getInstance().putString(KEY_MAP_BUTTON_CACHE, JSON.stringify(info));
    return info;
  }

  private async decodeWithFallback(
    source: image.ImageSource,
    mapWidth: number,
    mapHeight: number,
    label: string
  ): Promise<image.PixelMap> {
    const baseW: number = mapWidth > 0 ? mapWidth : 4096;
    const baseH: number = mapHeight > 0 ? mapHeight : 4096;
    const maxEdge: number = Math.max(baseW, baseH);

    for (let i: number = 0; i < MAP_MAX_EDGE_CANDIDATES.length; i++) {
      const cap: number = MAP_MAX_EDGE_CANDIDATES[i];
      let targetW: number = baseW;
      let targetH: number = baseH;
      if (maxEdge > cap) {
        const ratio: number = cap / maxEdge;
        targetW = Math.max(1, Math.round(baseW * ratio));
        targetH = Math.max(1, Math.round(baseH * ratio));
      }
      const decodeOpts: image.DecodingOptions = {
        desiredSize: {
          width: targetW,
          height: targetH
        },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      };
      try {
        Logger.info(TAG, `Trying map decode (${label}) ${baseW}x${baseH} -> ${targetW}x${targetH}`);
        return await source.createPixelMap(decodeOpts);
      } catch (decodeErr) {
        Logger.warn(TAG, `Decode failed at cap=${cap}: ${String(decodeErr)}`);
        if (i === MAP_MAX_EDGE_CANDIDATES.length - 1) {
          throw decodeErr as Error;
        }
      }
    }
    throw new Error('地图图片解码失败');
  }

  private setMemoryCache(pm: image.PixelMap, version: number): void {
    const old: image.PixelMap | null = this.cachedPixelMap;
    this.cachedPixelMap = pm;
    this.cachedVersion = version;
    if (old !== null && old !== pm) {
      old.release().catch(() => {
      });
    }
  }

  async loadDownsampledMapPixelMap(
    mapUrl: string,
    mapWidth: number,
    mapHeight: number,
    pictureVersion: number
  ): Promise<image.PixelMap> {
    // 1. 内存缓存命中：0ms 秒开
    const memHit: image.PixelMap | null = this.getCachedPixelMap(pictureVersion);
    if (memHit !== null) {
      Logger.info(TAG, `Using in-memory cached map v${pictureVersion}`);
      return memHit;
    }

    // 2. 磁盘缓存命中：免下载直接解码
    const cachePath: string = this.getMapCacheFilePath(pictureVersion);
    if (cachePath.length > 0) {
      try {
        if (fileIo.accessSync(cachePath)) {
          const diskSource: image.ImageSource = image.createImageSource(cachePath);
          try {
            const diskPm: image.PixelMap = await this.decodeWithFallback(
              diskSource,
              mapWidth,
              mapHeight,
              'disk'
            );
            this.setMemoryCache(diskPm, pictureVersion);
            return diskPm;
          } finally {
            try {
              await diskSource.release();
            } catch (_err) {
              // Ignore release error
            }
          }
        }
      } catch (diskErr) {
        Logger.warn(TAG, `Disk cache miss/error: ${String(diskErr)}`);
      }
    }

    // 3. 网络下载并落盘缓存
    const req: http.HttpRequest = http.createHttp();
    let imageSource: image.ImageSource | null = null;
    try {
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 30000,
        readTimeout: 30000
      };
      const response: http.HttpResponse = await req.request(mapUrl, options);
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`地图图片下载失败 (${response.responseCode})`);
      }
      const buffer: ArrayBuffer = response.result as ArrayBuffer;
      if (buffer === undefined || buffer.byteLength === 0) {
        throw new Error('地图图片数据为空');
      }

      if (cachePath.length > 0) {
        try {
          const file: fileIo.File = fileIo.openSync(
            cachePath,
            fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
          );
          fileIo.writeSync(file.fd, buffer);
          fileIo.closeSync(file);
          Logger.info(TAG, `Saved map disk cache: ${cachePath} (${buffer.byteLength} bytes)`);
        } catch (writeErr) {
          Logger.warn(TAG, `Failed to write map disk cache: ${String(writeErr)}`);
        }
      }

      imageSource = image.createImageSource(buffer);
      const pm: image.PixelMap = await this.decodeWithFallback(
        imageSource,
        mapWidth,
        mapHeight,
        'network'
      );
      this.setMemoryCache(pm, pictureVersion);
      return pm;
    } finally {
      if (imageSource !== null) {
        try {
          await imageSource.release();
        } catch (_err) {
          // Ignore release failure
        }
      }
      req.destroy();
    }
  }

  /**
   * 根据原图坐标 (mapX, mapY) 命中检测对应的校园建筑：
   * 1. 优先命中 building_list 中的建筑轮廓矩形
   * 2. 其次命中 tag_* 文字标签矩形
   * 3. 最后兜底匹配 260 原图像素内最近的建筑中心点
   */
  hitTestPlace(mapInfo: MapInfo, mapX: number, mapY: number): PlaceItem | null {
    const places: PlaceItem[] = mapInfo.place_list;
    for (let i: number = 0; i < places.length; i++) {
      const p: PlaceItem = places[i];
      for (let j: number = 0; j < p.building_list.length; j++) {
        const b: PlaceBuildingItem = p.building_list[j];
        if (
          mapX >= b.building_left && mapX <= b.building_right &&
          mapY >= b.building_top && mapY <= b.building_bottom
        ) {
          return p;
        }
      }
    }
    for (let i: number = 0; i < places.length; i++) {
      const p: PlaceItem = places[i];
      if (
        mapX >= p.tag_left && mapX <= p.tag_right &&
        mapY >= p.tag_top && mapY <= p.tag_bottom
      ) {
        return p;
      }
    }
    let nearest: PlaceItem | null = null;
    let bestDistSq: number = 260 * 260;
    for (let i: number = 0; i < places.length; i++) {
      const p: PlaceItem = places[i];
      const dx: number = mapX - p.place_center_x;
      const dy: number = mapY - p.place_center_y;
      const distSq: number = dx * dx + dy * dy;
      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        nearest = p;
      }
    }
    return nearest;
  }

  async getPlaceDetails(placeId: string): Promise<PlaceDetails> {
    const form: Record<string, string> = {
      'place_id': placeId
    };
    return await HttpClient.getInstance().postForm<PlaceDetails>(
      ApiPaths.MAP_DETAIL_SITE,
      form,
      false
    );
  }

  async searchPlace(keyword: string): Promise<string> {
    const form: Record<string, string> = {
      'place_search': keyword.trim()
    };
    const res: RawPlaceSearch = await HttpClient.getInstance().postForm<RawPlaceSearch>(
      ApiPaths.MAP_PLACE_SEARCH,
      form,
      false
    );
    return res !== undefined ? this.toStrId(res.place_id) : '';
  }

  async getFavorites(): Promise<string[]> {
    const res: RawFavoritePlaceSimple = await HttpClient.getInstance().get<RawFavoritePlaceSimple>(
      ApiPaths.MAP_COLLECT,
      undefined,
      true
    );
    const ids: string[] = [];
    if (res !== undefined && Array.isArray(res.place_id)) {
      for (let i: number = 0; i < res.place_id.length; i++) {
        ids.push(this.toStrId(res.place_id[i]));
      }
    }
    return ids;
  }

  async addFavorite(placeId: string): Promise<void> {
    const form: Record<string, string> = {
      'place_id': placeId
    };
    await HttpClient.getInstance().patchForm<ApiStatus>(
      ApiPaths.MAP_ADD_COLLECT,
      form,
      true
    );
  }

  async removeFavorite(placeId: string): Promise<void> {
    const form: Record<string, string> = {
      'place_id': placeId
    };
    await HttpClient.getInstance().deleteForm<ApiStatus>(
      ApiPaths.MAP_DELETE_COLLECT,
      form,
      true
    );
  }

  clearCache(): void {
    this.cachedPixelMap = null;
    this.cachedVersion = -1;
    const store: PreferencesStore = PreferencesStore.getInstance();
    store.remove(KEY_MAP_BASIC_CACHE);
    store.remove(KEY_MAP_BUTTON_CACHE);
    const dir: string = AppStorage.get<string>(AppStorageKeys.FILES_DIR) ?? '';
    if (dir.length > 0) {
      try {
        const files: string[] = fileIo.listFileSync(dir);
        for (let i: number = 0; i < files.length; i++) {
          const name: string = files[i];
          if (name.startsWith('campus_map_v') && name.endsWith('.png')) {
            try {
              fileIo.unlinkSync(`${dir}/${name}`);
            } catch (_unlinkErr) {
              // 忽略单个文件删除失败
            }
          }
        }
      } catch (err) {
        Logger.warn(TAG, `Failed to list map cache dir: ${String(err)}`);
      }
    }
    Logger.info(TAG, 'Cleared campus map cache');
  }
}
