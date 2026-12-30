/**
 * 建筑区域矩形坐标（对齐 GET /magipoke-stumap/basic 中的 building_list）
 */
export interface PlaceBuildingItem {
  building_left: number;
  building_right: number;
  building_top: number;
  building_bottom: number;
}

/**
 * 校园地图建筑基本项（对齐 GET /magipoke-stumap/basic）
 * 兼容后端返回的 number 或 string 类型 place_id
 */
export interface RawPlaceItem {
  place_name: string;
  place_id: string | number;
  place_center_x: number;
  place_center_y: number;
  building_list?: PlaceBuildingItem[];
  tag_left: number;
  tag_right: number;
  tag_top: number;
  tag_bottom: number;
}

export interface RawMapInfo {
  hot_word: string;
  place_list: RawPlaceItem[];
  map_url: string;
  map_width: number;
  map_height: number;
  map_background_color: string;
  picture_version: number;
  open_site: string | number;
}

export interface RawButtonInfoItem {
  title: string;
  place_id: (string | number)[];
  is_hot: boolean;
}

export interface RawButtonInfo {
  button_info: RawButtonInfoItem[];
}

export interface RawPlaceSearch {
  place_id: string | number;
}

export interface RawFavoritePlaceSimple {
  place_id: (string | number)[];
}

/**
 * 归一化后的地图数据结构（所有 ID 统一为 string）
 */
export interface PlaceItem {
  place_name: string;
  place_id: string;
  place_center_x: number;
  place_center_y: number;
  building_list: PlaceBuildingItem[];
  tag_left: number;
  tag_right: number;
  tag_top: number;
  tag_bottom: number;
}

export interface MapInfo {
  hot_word: string;
  place_list: PlaceItem[];
  map_url: string;
  map_width: number;
  map_height: number;
  map_background_color: string;
  picture_version: number;
  open_site: string;
}

export interface ButtonInfoItem {
  title: string;
  place_id: string[];
  is_hot: boolean;
}

export interface ButtonInfo {
  button_info: ButtonInfoItem[];
}

/**
 * 建筑详情（对齐 POST /magipoke-stumap/detailsite）
 */
export interface PlaceDetails {
  place_name: string;
  place_attribute?: string[];
  tags?: string[];
  images?: string[];
}
