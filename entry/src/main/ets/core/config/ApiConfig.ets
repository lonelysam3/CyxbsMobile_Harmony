import { PreferencesStore } from '../storage/PreferencesStore';

/**
 * 常用外部网址配置
 */
export class WebsiteUrls {
  static readonly APP_WEBSITE: string = 'https://m.app.redrock.team';
  static readonly ABOUT_US_WEBSITE: string = 'https://redrock.team';
  static readonly USER_AGREEMENT_URL: string =
    'https://fe-prod.redrock.team/redrock-cqapp-protocol/user-agreement/index.html?hideTitle=true';
  static readonly PRIVACY_POLICY_URL: string =
    'https://fe-prod.redrock.team/redrock-cqapp-protocol/privacy-notice/index.html?hideTitle=true';
  static readonly GITHUB_REPO_URL: string = 'https://github.com/lonelysam3/CyxbsMobile_Harmony';
}

/**
 * 后端接口路径常量（对齐 RedrockMobile/CyxbsMobile 现行接口）
 */
export class ApiPaths {
  // 登录与 Token
  static readonly TOKEN: string = '/magipoke/token';
  static readonly TOKEN_REFRESH: string = '/magipoke/token/refresh';

  // 课表与校历
  static readonly COURSE_STUDENT: string = '/magipoke-jwzx/kebiao';
  static readonly NOW_STATUS: string = '/magipoke-jwzx/nowStatus';
  static readonly SCHOOL_CALENDAR_CDN: string = '/magipoke-jwzx/schoolCalendarCDN';
  static readonly COURSE_RELEVANCE: string = '/magipoke-jwzx/kebiao/relevance/';
  static readonly SEARCH_PEOPLE: string = '/magipoke-jwzx/search/people';

  // 空教室
  static readonly EMPTY_ROOM: string = '/magipoke-jwzx/roomEmpty';

  // 校园手绘地图
  static readonly MAP_BASIC: string = '/magipoke-stumap/basic';
  static readonly MAP_BUTTON: string = '/magipoke-stumap/button';
  static readonly MAP_DETAIL_SITE: string = '/magipoke-stumap/detailsite';
  static readonly MAP_PLACE_SEARCH: string = '/magipoke-stumap/placesearch';
  static readonly MAP_COLLECT: string = '/magipoke-stumap/rockmap/collect';
  static readonly MAP_ADD_COLLECT: string = '/magipoke-stumap/rockmap/addkeep';
  static readonly MAP_DELETE_COLLECT: string = '/magipoke-stumap/rockmap/deletekeep';

  // 个人信息
  static readonly PERSON_INFO: string = '/magipoke/person/info';
  static readonly PERSON_UPLOAD_AVATAR: string = '/magipoke/person/upload/avatar';
}

/**
 * API 环境配置（默认生产环境 be-prod.redrock.team，可切换至测试环境 be-dev.redrock.team）
 */
export class ApiConfig {
  static readonly PROD_BASE_URL: string = 'https://be-prod.redrock.team';
  static readonly DEV_BASE_URL: string = 'https://be-dev.redrock.team';
  private static readonly KEY_IS_DEV_ENV: string = 'api_is_dev_env';

  static isDevEnv: boolean = false;

  static init(): void {
    ApiConfig.isDevEnv = PreferencesStore.getInstance().getBoolean(ApiConfig.KEY_IS_DEV_ENV, false);
  }

  static setDevEnv(isDev: boolean): void {
    ApiConfig.isDevEnv = isDev;
    PreferencesStore.getInstance().putBoolean(ApiConfig.KEY_IS_DEV_ENV, isDev);
  }

  static getBaseUrl(): string {
    return ApiConfig.isDevEnv ? ApiConfig.DEV_BASE_URL : ApiConfig.PROD_BASE_URL;
  }

  static buildUrl(path: string): string {
    const normalizedPath: string = path.startsWith('/') ? path : `/${path}`;
    return `${ApiConfig.getBaseUrl()}${normalizedPath}`;
  }
}
