import { ApiPaths } from '../../core/config/ApiConfig';
import { HttpClient } from '../../core/network/HttpClient';
import { PreferencesStore } from '../../core/storage/PreferencesStore';

const KEY_CDN_URL: string = 'discover_school_calendar_cdn_url';
const KEY_PIC_VERSION: string = 'discover_school_calendar_pic_version';

/**
 * 校历 CDN 元数据（对齐上游 GET /magipoke-jwzx/schoolCalendarCDN）
 */
export interface SchoolCalendarCdnBean {
  cdn_url: string;
  pic_version: number;
}

/**
 * 校历图片仓库（元数据本地缓存 + 版本化 CDN 地址）
 */
export class CalendarRepository {
  private static instance: CalendarRepository | null = null;

  static getInstance(): CalendarRepository {
    if (CalendarRepository.instance === null) {
      CalendarRepository.instance = new CalendarRepository();
    }
    return CalendarRepository.instance;
  }

  /**
   * 构造带版本参数的校历图片地址，避免旧缓存未及时失效
   */
  static buildVersionedImageUrl(bean: SchoolCalendarCdnBean): string {
    const cdnUrl: string = bean.cdn_url;
    const fragmentIndex: number = cdnUrl.indexOf('#');
    const urlWithoutFragment: string = fragmentIndex >= 0 ? cdnUrl.substring(0, fragmentIndex) : cdnUrl;
    const fragment: string = fragmentIndex >= 0 ? cdnUrl.substring(fragmentIndex) : '';
    const separator: string = urlWithoutFragment.indexOf('?') >= 0 ? '&' : '?';
    return `${urlWithoutFragment}${separator}cyxbs_calendar=${bean.pic_version}${fragment}`;
  }

  getCachedCalendar(): SchoolCalendarCdnBean | null {
    const store: PreferencesStore = PreferencesStore.getInstance();
    const url: string = store.getString(KEY_CDN_URL, '').trim();
    const version: number = store.getNumber(KEY_PIC_VERSION, -1);
    if (url.length === 0 || version < 0) {
      return null;
    }
    return {
      cdn_url: url,
      pic_version: version
    };
  }

  clearCache(): void {
    const store: PreferencesStore = PreferencesStore.getInstance();
    store.remove(KEY_CDN_URL);
    store.remove(KEY_PIC_VERSION);
  }

  private saveCachedCalendar(bean: SchoolCalendarCdnBean): void {
    const store: PreferencesStore = PreferencesStore.getInstance();
    store.putString(KEY_CDN_URL, bean.cdn_url);
    store.putNumber(KEY_PIC_VERSION, bean.pic_version);
  }

  async fetchCalendarCdn(): Promise<SchoolCalendarCdnBean> {
    const bean: SchoolCalendarCdnBean = await HttpClient.getInstance().get<SchoolCalendarCdnBean>(
      ApiPaths.SCHOOL_CALENDAR_CDN,
      undefined,
      false
    );
    if (bean === undefined || bean.cdn_url === undefined || bean.cdn_url.trim().length === 0) {
      throw new Error('未获取到有效的校历图片地址');
    }
    const normalized: SchoolCalendarCdnBean = {
      cdn_url: bean.cdn_url.trim(),
      pic_version: typeof bean.pic_version === 'number' ? bean.pic_version : 0
    };
    this.saveCachedCalendar(normalized);
    return normalized;
  }
}
