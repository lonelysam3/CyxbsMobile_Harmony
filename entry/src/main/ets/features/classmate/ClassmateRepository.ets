import { ApiPaths } from '../../core/config/ApiConfig';
import { ApiStatus } from '../../core/network/ApiModels';
import { HttpClient } from '../../core/network/HttpClient';
import { PreferencesStore } from '../../core/storage/PreferencesStore';
import { LinkStuBean, StudentItem, StudentRawItem } from './ClassmateModels';

const KEY_SEARCH_HISTORY: string = 'classmate_search_history';
const MAX_SEARCH_HISTORY: number = 10;

/**
 * 同学课表数据仓库（搜人 + 关联课表增删查）
 */
export class ClassmateRepository {
  private static instance: ClassmateRepository | null = null;

  static getInstance(): ClassmateRepository {
    if (ClassmateRepository.instance === null) {
      ClassmateRepository.instance = new ClassmateRepository();
    }
    return ClassmateRepository.instance;
  }

  async searchPeople(keyword: string): Promise<StudentItem[]> {
    const trimmed: string = keyword.trim();
    if (trimmed.length === 0) {
      return [];
    }
    const query: Record<string, string> = {
      'stu': trimmed
    };
    const rawList: StudentRawItem[] = await HttpClient.getInstance().get<StudentRawItem[]>(
      ApiPaths.SEARCH_PEOPLE,
      query,
      true
    );
    const result: StudentItem[] = [];
    if (rawList !== undefined && Array.isArray(rawList)) {
      for (let i: number = 0; i < rawList.length; i++) {
        const raw: StudentRawItem = rawList[i];
        const stuNum: string = raw.stunum !== undefined && raw.stunum.length > 0
          ? raw.stunum
          : (raw.stu_num !== undefined ? raw.stu_num : '');
        const name: string = raw.name !== undefined && raw.name.length > 0
          ? raw.name
          : (raw.stu_name !== undefined ? raw.stu_name : '');
        if (stuNum.length === 0 || name.length === 0) {
          continue;
        }
        const item: StudentItem = {
          stuNum: stuNum,
          name: name,
          major: raw.major !== undefined ? raw.major : '',
          depart: raw.depart !== undefined ? raw.depart : '',
          classNum: raw.classnum !== undefined ? raw.classnum : '',
          grade: raw.grade !== undefined ? raw.grade : ''
        };
        result.push(item);
      }
    }
    return result;
  }

  async getLinkStudent(): Promise<LinkStuBean | null> {
    const bean: LinkStuBean = await HttpClient.getInstance().get<LinkStuBean>(
      ApiPaths.COURSE_RELEVANCE,
      undefined,
      true
    );
    if (bean === undefined || bean.stuNum === undefined || bean.stuNum.length === 0) {
      return null;
    }
    return bean;
  }

  async changeLinkStudent(targetStuNum: string): Promise<LinkStuBean> {
    const form: Record<string, string> = {
      'stuNum': targetStuNum.trim()
    };
    return await HttpClient.getInstance().putForm<LinkStuBean>(
      ApiPaths.COURSE_RELEVANCE,
      form,
      true
    );
  }

  getSearchHistory(): string[] {
    const raw: string = PreferencesStore.getInstance().getString(KEY_SEARCH_HISTORY, '');
    if (raw.length === 0) {
      return [];
    }
    try {
      const parsed: string[] = JSON.parse(raw) as string[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      const cleaned: string[] = [];
      for (let i: number = 0; i < parsed.length; i++) {
        const item: string = parsed[i];
        if (typeof item === 'string' && item.trim().length > 0) {
          cleaned.push(item.trim());
        }
      }
      return cleaned;
    } catch (_err) {
      return [];
    }
  }

  addSearchHistory(keyword: string): string[] {
    const trimmed: string = keyword.trim();
    const current: string[] = this.getSearchHistory();
    if (trimmed.length === 0) {
      return current;
    }
    const next: string[] = [trimmed];
    for (let i: number = 0; i < current.length; i++) {
      if (current[i] !== trimmed) {
        next.push(current[i]);
      }
    }
    const limited: string[] = next.slice(0, MAX_SEARCH_HISTORY);
    PreferencesStore.getInstance().putString(KEY_SEARCH_HISTORY, JSON.stringify(limited));
    return limited;
  }

  clearSearchHistory(): void {
    PreferencesStore.getInstance().remove(KEY_SEARCH_HISTORY);
  }

  async deleteLinkStudent(): Promise<void> {
    await HttpClient.getInstance().deleteNoBody<ApiStatus>(
      ApiPaths.COURSE_RELEVANCE,
      true
    );
  }
}
