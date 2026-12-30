import { http } from '@kit.NetworkKit';
import { ApiConfig, ApiPaths } from '../config/ApiConfig';
import { PreferencesStore } from '../storage/PreferencesStore';
import { AppStorageKeys } from '../theme/M3Theme';
import { Logger } from '../utils/Logger';
import { ApiWrapper, JwtHelper, StoredAccountToken, TokenResponse, UserInfo } from './ApiModels';

const TAG: string = 'TokenManager';
const KEY_ACCOUNT_TOKEN: string = 'cyxbs_account_token';
const KEY_USER_INFO: string = 'cyxbs_user_info';
const KEY_IS_TOURIST: string = 'cyxbs_is_tourist';

// 提前 10 分钟视为需要刷新；refreshToken 默认 45 天有效
const REFRESH_MARGIN_MS: number = 10 * 60 * 1000;
const REFRESH_TOKEN_TTL_MS: number = 45 * 24 * 60 * 60 * 1000;
const DEFAULT_TOKEN_TTL_MS: number = 2 * 60 * 60 * 1000;

interface RefreshRequestBody {
  refreshToken: string;
}

/**
 * 账户会话与 JWT Token 生命周期管理器
 * - 使用单飞 Promise 合并并发刷新请求
 * - 自动同步登录态至 AppStorage 供 UI 响应
 */
export class TokenManager {
  private static instance: TokenManager | null = null;
  private currentToken: StoredAccountToken | null = null;
  private userInfo: UserInfo | null = null;
  private isTourist: boolean = false;
  private userVersion: number = 0;
  private refreshPromise: Promise<string | null> | null = null;

  static getInstance(): TokenManager {
    if (TokenManager.instance === null) {
      TokenManager.instance = new TokenManager();
    }
    return TokenManager.instance;
  }

  init(): void {
    const store: PreferencesStore = PreferencesStore.getInstance();
    this.isTourist = store.getBoolean(KEY_IS_TOURIST, false);
    const raw: string = store.getString(KEY_ACCOUNT_TOKEN, '');
    if (raw.length > 0) {
      try {
        const parsed: StoredAccountToken = JSON.parse(raw) as StoredAccountToken;
        if (parsed.token.length > 0 && parsed.stuNum.length > 0) {
          this.currentToken = parsed;
        } else {
          this.currentToken = null;
        }
      } catch (err) {
        Logger.warn(TAG, `Failed to parse stored token, clearing: ${String(err)}`);
        this.currentToken = null;
        store.remove(KEY_ACCOUNT_TOKEN);
      }
    }
    const rawUser: string = store.getString(KEY_USER_INFO, '');
    if (rawUser.length > 0 && this.currentToken !== null) {
      try {
        const parsedUser: UserInfo = JSON.parse(rawUser) as UserInfo;
        if (parsedUser.stunum === this.currentToken.stuNum) {
          this.userInfo = parsedUser;
        } else {
          store.remove(KEY_USER_INFO);
        }
      } catch (_err) {
        store.remove(KEY_USER_INFO);
      }
    }
    this.syncAppStorage();
  }

  saveUserInfo(info: UserInfo): void {
    this.userInfo = info;
    PreferencesStore.getInstance().putString(KEY_USER_INFO, JSON.stringify(info));
    this.syncAppStorage();
  }

  getUserInfo(): UserInfo | null {
    return this.userInfo;
  }

  saveLogin(stuNum: string, token: string, refreshToken: string): void {
    const now: number = Date.now();
    const parsedExp: number = JwtHelper.parseExpMillis(token);
    const stored: StoredAccountToken = {
      stuNum: stuNum,
      token: token,
      refreshToken: refreshToken,
      tokenExpiredAt: parsedExp > 0 ? parsedExp : now + DEFAULT_TOKEN_TTL_MS,
      refreshTokenExpiredAt: now + REFRESH_TOKEN_TTL_MS
    };
    this.currentToken = stored;
    this.isTourist = false;

    const store: PreferencesStore = PreferencesStore.getInstance();
    store.putString(KEY_ACCOUNT_TOKEN, JSON.stringify(stored));
    store.putBoolean(KEY_IS_TOURIST, false);
    this.syncAppStorage();
    Logger.info(TAG, `Saved login session for ${stuNum}`);
  }

  enterTouristMode(): void {
    this.currentToken = null;
    this.userInfo = null;
    this.isTourist = true;
    const store: PreferencesStore = PreferencesStore.getInstance();
    store.remove(KEY_ACCOUNT_TOKEN);
    store.remove(KEY_USER_INFO);
    store.putBoolean(KEY_IS_TOURIST, true);
    this.syncAppStorage();
  }

  logout(): void {
    this.currentToken = null;
    this.userInfo = null;
    this.isTourist = false;
    const store: PreferencesStore = PreferencesStore.getInstance();
    store.remove(KEY_ACCOUNT_TOKEN);
    store.remove(KEY_USER_INFO);
    store.putBoolean(KEY_IS_TOURIST, false);
    this.syncAppStorage();
    Logger.info(TAG, 'User logged out');
  }

  isLoggedIn(): boolean {
    return this.currentToken !== null && this.currentToken.token.length > 0;
  }

  isTouristMode(): boolean {
    return this.isTourist;
  }

  getStuNum(): string {
    return this.currentToken !== null ? this.currentToken.stuNum : '';
  }

  getRawToken(): string {
    return this.currentToken !== null ? this.currentToken.token : '';
  }

  /**
   * 获取可用的 Access Token；若即将过期则自动触发单飞刷新
   */
  async getValidToken(): Promise<string | null> {
    const token: StoredAccountToken | null = this.currentToken;
    if (token === null) {
      return null;
    }
    const now: number = Date.now();
    if (token.tokenExpiredAt - now > REFRESH_MARGIN_MS) {
      return token.token;
    }
    return await this.refreshTokenSingleFlight();
  }

  /**
   * 单飞刷新 Token（并发请求共享同一次刷新 Promise）
   */
  async refreshTokenSingleFlight(): Promise<string | null> {
    if (this.refreshPromise !== null) {
      return await this.refreshPromise;
    }
    this.refreshPromise = this.performRefresh();
    try {
      return await this.refreshPromise;
    } finally {
      this.refreshPromise = null;
    }
  }

  private async performRefresh(): Promise<string | null> {
    const current: StoredAccountToken | null = this.currentToken;
    if (current === null || current.refreshToken.length === 0) {
      return null;
    }
    if (Date.now() >= current.refreshTokenExpiredAt) {
      Logger.warn(TAG, 'Refresh token expired, clearing session');
      this.logout();
      return null;
    }

    const req: http.HttpRequest = http.createHttp();
    try {
      const body: RefreshRequestBody = { refreshToken: current.refreshToken };
      const headers: Record<string, string> = {
        'Content-Type': 'application/json'
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: JSON.stringify(body),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 15000
      };
      const url: string = ApiConfig.buildUrl(ApiPaths.TOKEN_REFRESH);
      const response: http.HttpResponse = await req.request(url, options);
      if (response.responseCode < 200 || response.responseCode >= 300) {
        Logger.warn(TAG, `Refresh failed with HTTP ${response.responseCode}`);
        if (response.responseCode === 400 || response.responseCode === 401) {
          this.logout();
        }
        return null;
      }
      const text: string = typeof response.result === 'string' ? response.result : String(response.result);
      const wrapper: ApiWrapper<TokenResponse> = JSON.parse(text) as ApiWrapper<TokenResponse>;
      if ((wrapper.status === 10000 || wrapper.status === 200) && wrapper.data !== undefined) {
        this.saveLogin(current.stuNum, wrapper.data.token, wrapper.data.refreshToken);
        return wrapper.data.token;
      }
      Logger.warn(TAG, `Refresh business failed: ${wrapper.status} ${wrapper.info}`);
      return null;
    } catch (err) {
      Logger.error(TAG, `Refresh network error: ${String(err)}`);
      return null;
    } finally {
      req.destroy();
    }
  }

  private syncAppStorage(): void {
    const resolvedName: string = this.userInfo !== null && this.userInfo.username.length > 0
      ? this.userInfo.username
      : this.getStuNum();
    const resolvedAvatar: string = this.userInfo !== null && this.userInfo.photo_src !== undefined
      ? this.userInfo.photo_src
      : '';
    AppStorage.setOrCreate<boolean>(AppStorageKeys.AUTH_LOGGED_IN, this.isLoggedIn());
    AppStorage.setOrCreate<boolean>(AppStorageKeys.AUTH_TOURIST, this.isTourist);
    AppStorage.setOrCreate<string>(AppStorageKeys.AUTH_STU_NUM, this.getStuNum());
    AppStorage.setOrCreate<string>(AppStorageKeys.AUTH_USER_NAME, resolvedName);
    AppStorage.setOrCreate<string>(AppStorageKeys.AUTH_USER_AVATAR, resolvedAvatar);
    this.userVersion++;
    AppStorage.setOrCreate<number>(AppStorageKeys.AUTH_USER_VERSION, this.userVersion);
  }
}
