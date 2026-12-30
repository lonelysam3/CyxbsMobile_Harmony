import { http } from '@kit.NetworkKit';
import { ApiConfig } from '../config/ApiConfig';
import { Logger } from '../utils/Logger';
import { ApiException, ApiStatus, ApiWrapper } from './ApiModels';
import { TokenManager } from './TokenManager';

const TAG: string = 'HttpClient';
const DEFAULT_TIMEOUT_MS: number = 15000;

/**
 * 统一 HTTP 网络客户端（基于 @kit.NetworkKit）
 * - 支持 GET / POST JSON / POST Form / PUT Form / PATCH Form / DELETE Form
 * - 自动注入 Bearer Token 并在 401 时尝试单飞刷新后重试一次
 * - 统一解包 ApiWrapper<T>（兼容 status === 10000 或 status === 200）
 */
export class HttpClient {
  private static instance: HttpClient | null = null;

  static getInstance(): HttpClient {
    if (HttpClient.instance === null) {
      HttpClient.instance = new HttpClient();
    }
    return HttpClient.instance;
  }

  async get<T>(
    path: string,
    queryParams?: Record<string, string>,
    requireAuth: boolean = true
  ): Promise<T> {
    const fullPath: string = this.appendQueryParams(path, queryParams);
    return await this.request<T>(http.RequestMethod.GET, fullPath, undefined, undefined, requireAuth);
  }

  async postJson<T>(
    path: string,
    bodyJson: string,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.request<T>(
      http.RequestMethod.POST,
      path,
      bodyJson,
      'application/json',
      requireAuth
    );
  }

  async postForm<T>(
    path: string,
    formFields: Record<string, string>,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.request<T>(
      http.RequestMethod.POST,
      path,
      this.encodeForm(formFields),
      'application/x-www-form-urlencoded',
      requireAuth
    );
  }

  /**
   * POST 表单并返回完整响应 JSON（用于顶层包含 nowWeek 等附加字段的接口）
   */
  async postFormRaw<T>(
    path: string,
    formFields: Record<string, string>,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.requestRaw<T>(
      http.RequestMethod.POST,
      path,
      this.encodeForm(formFields),
      'application/x-www-form-urlencoded',
      requireAuth
    );
  }

  async putForm<T>(
    path: string,
    formFields: Record<string, string>,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.request<T>(
      http.RequestMethod.PUT,
      path,
      this.encodeForm(formFields),
      'application/x-www-form-urlencoded',
      requireAuth
    );
  }

  async patchForm<T>(
    path: string,
    formFields: Record<string, string>,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.request<T>(
      http.RequestMethod.PUT,
      path,
      this.encodeForm(formFields),
      'application/x-www-form-urlencoded',
      requireAuth,
      'PATCH'
    );
  }

  async deleteForm<T>(
    path: string,
    formFields: Record<string, string>,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.request<T>(
      http.RequestMethod.DELETE,
      path,
      this.encodeForm(formFields),
      'application/x-www-form-urlencoded',
      requireAuth
    );
  }

  /**
   * 无请求体的 DELETE 请求（如取消关联课表）
   */
  async deleteNoBody<T>(
    path: string,
    requireAuth: boolean = true
  ): Promise<T> {
    return await this.request<T>(
      http.RequestMethod.DELETE,
      path,
      undefined,
      undefined,
      requireAuth
    );
  }

  /**
   * multipart/form-data PUT 上传（返回 data 字段）
   */
  async putMultipart<T>(
    path: string,
    formParts: Array<http.MultiFormData>,
    requireAuth: boolean = true
  ): Promise<T> {
    const wrapper: ApiWrapper<T> = await this.requestMultipartRaw<ApiWrapper<T>>(
      http.RequestMethod.PUT,
      path,
      formParts,
      requireAuth
    );
    return wrapper.data as T;
  }

  /**
   * multipart/form-data PUT 上传（仅校验并返回通用 ApiStatus）
   */
  async putMultipartStatus(
    path: string,
    formParts: Array<http.MultiFormData>,
    requireAuth: boolean = true
  ): Promise<ApiStatus> {
    return await this.requestMultipartRaw<ApiStatus>(
      http.RequestMethod.PUT,
      path,
      formParts,
      requireAuth
    );
  }

  private async requestMultipartRaw<T>(
    method: http.RequestMethod,
    path: string,
    formParts: Array<http.MultiFormData>,
    requireAuth: boolean,
    isRetry: boolean = false
  ): Promise<T> {
    const req: http.HttpRequest = http.createHttp();
    const url: string = ApiConfig.buildUrl(path);
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'multipart/form-data'
      };
      if (requireAuth) {
        const token: string | null = await TokenManager.getInstance().getValidToken();
        if (token !== null && token.length > 0) {
          headers['Authorization'] = `Bearer ${token}`;
        }
      }

      const options: http.HttpRequestOptions = {
        method: method,
        header: headers,
        multiFormDataList: formParts,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: DEFAULT_TIMEOUT_MS,
        readTimeout: DEFAULT_TIMEOUT_MS
      };

      const response: http.HttpResponse = await req.request(url, options);
      const httpCode: number = response.responseCode;
      const text: string = typeof response.result === 'string' ? response.result : String(response.result);

      if (httpCode === 401 && requireAuth && !isRetry) {
        Logger.warn(TAG, `401 on multipart ${path}, attempting token refresh`);
        const refreshed: string | null = await TokenManager.getInstance().refreshTokenSingleFlight();
        if (refreshed !== null) {
          return await this.requestMultipartRaw<T>(method, path, formParts, requireAuth, true);
        }
        throw new ApiException(401, '登录已过期，请重新登录', 401);
      }

      if (httpCode < 200 || httpCode >= 300) {
        let errCode: number = httpCode;
        let errMsg: string = `请求失败 (${httpCode})`;
        try {
          const errWrapper: ApiWrapper<Object> = JSON.parse(text) as ApiWrapper<Object>;
          if (typeof errWrapper.status === 'number') {
            errCode = errWrapper.status;
          }
          if (typeof errWrapper.info === 'string' && errWrapper.info.length > 0) {
            errMsg = errWrapper.info;
          }
        } catch (_parseErr) {
          // 保留默认错误信息
        }
        throw new ApiException(errCode, errMsg, httpCode);
      }

      const statusWrapper: ApiWrapper<Object> = JSON.parse(text) as ApiWrapper<Object>;
      if (!this.isSuccessStatus(statusWrapper.status, statusWrapper.info)) {
        throw new ApiException(statusWrapper.status, this.extractErrorMessage(statusWrapper, '业务请求失败'), httpCode);
      }
      return JSON.parse(text) as T;
    } finally {
      req.destroy();
    }
  }

  private isSuccessStatus(status: number, info?: string): boolean {
    return status === 10000 || status === 200 || (status === 233 && info === 'success');
  }

  private extractErrorMessage(wrapper: ApiWrapper<Object>, fallback: string): string {
    if (typeof wrapper.error === 'string' && wrapper.error.trim().length > 0) {
      const errText: string = wrapper.error.trim();
      if (errText === 'redis: nil') {
        return '后端暂无该时段数据 (redis: nil)';
      }
      if (wrapper.info === undefined || wrapper.info.length === 0 || wrapper.info === 'failure') {
        return errText;
      }
      return `${wrapper.info} (${errText})`;
    }
    return wrapper.info !== undefined && wrapper.info.length > 0 ? wrapper.info : fallback;
  }

  private async request<T>(
    method: http.RequestMethod,
    path: string,
    body: string | undefined,
    contentType: string | undefined,
    requireAuth: boolean,
    methodOverride?: string,
    isRetry: boolean = false
  ): Promise<T> {
    const wrapper: ApiWrapper<T> = await this.requestRaw<ApiWrapper<T>>(
      method,
      path,
      body,
      contentType,
      requireAuth,
      methodOverride,
      isRetry
    );
    return wrapper.data as T;
  }

  private async requestRaw<T>(
    method: http.RequestMethod,
    path: string,
    body: string | undefined,
    contentType: string | undefined,
    requireAuth: boolean,
    methodOverride?: string,
    isRetry: boolean = false
  ): Promise<T> {
    const req: http.HttpRequest = http.createHttp();
    const url: string = ApiConfig.buildUrl(path);
    try {
      const headers: Record<string, string> = {};
      if (contentType !== undefined) {
        headers['Content-Type'] = contentType;
      }
      if (methodOverride !== undefined) {
        headers['X-HTTP-Method-Override'] = methodOverride;
      }
      if (requireAuth) {
        const token: string | null = await TokenManager.getInstance().getValidToken();
        if (token !== null && token.length > 0) {
          headers['Authorization'] = `Bearer ${token}`;
        }
      }

      const options: http.HttpRequestOptions = {
        method: method,
        header: headers,
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: DEFAULT_TIMEOUT_MS,
        readTimeout: DEFAULT_TIMEOUT_MS
      };

      const response: http.HttpResponse = await req.request(url, options);
      const httpCode: number = response.responseCode;
      const text: string = typeof response.result === 'string' ? response.result : String(response.result);

      if (httpCode === 401 && requireAuth && !isRetry) {
        Logger.warn(TAG, `401 on ${path}, attempting token refresh`);
        const refreshed: string | null = await TokenManager.getInstance().refreshTokenSingleFlight();
        if (refreshed !== null) {
          return await this.requestRaw<T>(method, path, body, contentType, requireAuth, methodOverride, true);
        }
        throw new ApiException(401, '登录已过期，请重新登录', 401);
      }

      if (httpCode < 200 || httpCode >= 300) {
        let errCode: number = httpCode;
        let errMsg: string = `请求失败 (${httpCode})`;
        try {
          const errWrapper: ApiWrapper<Object> = JSON.parse(text) as ApiWrapper<Object>;
          if (typeof errWrapper.status === 'number') {
            errCode = errWrapper.status;
          }
          if (typeof errWrapper.info === 'string' && errWrapper.info.length > 0) {
            errMsg = errWrapper.info;
          }
        } catch (_parseErr) {
          // 保留默认错误信息
        }
        throw new ApiException(errCode, errMsg, httpCode);
      }

      const statusWrapper: ApiWrapper<Object> = JSON.parse(text) as ApiWrapper<Object>;
      if (!this.isSuccessStatus(statusWrapper.status, statusWrapper.info)) {
        throw new ApiException(statusWrapper.status, this.extractErrorMessage(statusWrapper, '业务请求失败'), httpCode);
      }
      return JSON.parse(text) as T;
    } finally {
      req.destroy();
    }
  }

  private appendQueryParams(path: string, params?: Record<string, string>): string {
    if (params === undefined) {
      return path;
    }
    const encoded: string = this.encodeForm(params);
    if (encoded.length === 0) {
      return path;
    }
    const sep: string = path.includes('?') ? '&' : '?';
    return `${path}${sep}${encoded}`;
  }

  private encodeForm(fields: Record<string, string>): string {
    const keys: string[] = Object.keys(fields);
    const pairs: string[] = [];
    for (let i: number = 0; i < keys.length; i++) {
      const k: string = keys[i];
      pairs.push(`${encodeURIComponent(k)}=${encodeURIComponent(fields[k])}`);
    }
    return pairs.join('&');
  }
}
